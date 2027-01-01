extends Node3D
## Outdoor instance of the original courts. Keep the scene, player and camera
## owned by Town. Only the park gets translated, including all rail markers.
const LAYOUT := "res://game/skatepark/skatepark_layout.tscn"
const ART := "res://game/skatepark/art/park_art.gd"
const VISIT := "res://game/skatepark/skate_park_visit.gd"
const BASIN := Rect2(32,-17,26,34)
var town: Node3D
var infill: StaticBody3D
var layer: int
var mask: int
var courts: Node3D
var visit
# Only publish courts and visit together after art, collision and UI are ready.
const PARTS := [LAYOUT, ART, VISIT]
enum Phase { LOAD, INSTANTIATE, ATTACH, DECORATE, SIGNS, OPEN }
var prepared := []
var _phase := Phase.LOAD
var _pending: Node3D
var _art_step := 0
var _last_frame := -1
var roads := {}
var trails: Dictionary
const Motion := preload("res://game/skatepark/skate_motion.gd")
const Street := preload("res://game/home/neighborhood/cedar_grove.gd")

func setup(host: Node3D, origin: Vector2, patch: StaticBody3D, water: ShaderMaterial) -> void:
	name = "BirchSkatePark"
	town = host
	# Lift the existing grass by 15 mm to clear the continuous terrain.
	position = Vector3(origin.x,.015,origin.y)
	trails = patch.get_parent().get_meta("trails",{})
	for tile in town.get_node("TownLayout/TownScenery/Roads").get_children():
		if tile.name.begins_with("Road_"):
			roads[Vector2i(roundi(tile.global_position.x/12.),roundi(tile.global_position.z/12.))] = true
	infill = patch
	layer = patch.collision_layer
	mask = patch.collision_mask
	water.set_shader_parameter("dry_pool",origin+Vector2(45,0))
	if OS.has_feature("web") and not get_tree().has_meta("mainland_plaza_shader"):
		_prepare_surface(town.camera)

# Draw the exact court shader once during Town's covered first frame.
# Only the program stays resident. The park, its textures and collision
# still stream at the usual distance, including on a return from Town.
func _prepare_surface(camera: Camera3D) -> void:
	var material := ShaderMaterial.new()
	material.shader = load("res://game/skatepark/art/plaza.gdshader")
	var sample_mesh := QuadMesh.new()
	sample_mesh.size = Vector2(.012,.012)
	var sample := MeshInstance3D.new()
	sample.mesh = sample_mesh
	sample.material_override = material
	sample.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sample.position.z = -1.
	camera.add_child(sample)
	await RenderingServer.frame_post_draw
	if is_instance_valid(sample): sample.queue_free()
	if is_inside_tree(): get_tree().set_meta("mainland_plaza_shader",material.shader)

func _physics_process(_dt: float) -> void:
	var local := to_local(town.player.global_position)
	var distance := Vector2(local.x,local.z).length()
	if courts:
		if distance > 300. and not visit.modal_open():
			patch_floor(true)
			visit = null
			courts.free()
			courts = null
		return
	# Keep partially prepared work across small reversals at the stream edge.
	if distance > 300.:
		if not prepared.is_empty(): _discard_build()
		return
	if distance > 245. and prepared.is_empty(): return
	# Physics can catch up for several ticks before Web presents another frame.
	# Direct spawns inside the safety radius still need the floor immediately.
	var frame := Engine.get_process_frames()
	if distance > 80. and frame == _last_frame: return
	_last_frame = frame
	_build_step()
	while distance <= 80. and not courts and is_physics_processing():
		_build_step()

func _exit_tree() -> void:
	_discard_build()

func _discard_build() -> void:
	if _pending:
		_pending.free()
		_pending = null
	_reset_build()

func _reset_build() -> void:
	prepared.clear()
	_phase = Phase.LOAD
	_art_step = 0

func _build_step() -> void:
	match _phase:
		Phase.LOAD:
			var path: String = PARTS[prepared.size()]
			var resource := load(path)
			if not resource:
				push_error("Cannot load Birch skate park resource " + path)
				_discard_build()
				set_physics_process(false)
				return
			prepared.append(resource)
			if prepared.size() == PARTS.size(): _phase = Phase.INSTANTIATE
		Phase.INSTANTIATE:
			var scene: PackedScene = prepared[0]
			_pending = Node3D.new()
			_pending.name = "Courts"
			_pending.hide()
			var layout := scene.instantiate()
			layout.get_node("Boundary/PreviewPathEnd").free()
			open_annex(layout.get_node("StreetAnnex/Boundary/West"))
			_pending.add_child(layout)
			_phase = Phase.ATTACH
		Phase.ATTACH:
			# Paving and sign placement need global transforms.
			add_child(_pending)
			_phase = Phase.DECORATE
		Phase.DECORATE:
			var art = prepared[1]
			art.apply_step(_pending,true,_art_step)
			_art_step += 1
			if _art_step == art.Step.size(): _phase = Phase.SIGNS
		Phase.SIGNS:
			directions(_pending)
			_phase = Phase.OPEN
		Phase.OPEN:
			var layer_ui := CanvasLayer.new()
			layer_ui.name = "QuestHUD"
			layer_ui.layer = 25
			_pending.add_child(layer_ui)
			visit = prepared[2].new()
			_pending.add_child(visit)
			visit.setup(_pending,town)
			courts = _pending
			_pending = null
			_reset_build()
			patch_floor(false)
			courts.show()

func patch_floor(enabled: bool) -> void:
	infill.visible = enabled
	infill.collision_layer = layer if enabled else 0
	infill.collision_mask = mask if enabled else 0

func in_pool(point: Vector3) -> bool:
	var local := to_local(point)
	return courts != null and local.y >= -4. and BASIN.has_point(Vector2(local.x,local.z))

# The fence line defines the lesson area, including the open gates.
func inside(point: Vector3) -> bool:
	if not courts: return false
	var local := to_local(point)
	return local.x>=-59.5 and local.x<=62. and absf(local.z)<=25.

func _street(at: Vector3) -> bool:
	if roads.has(Vector2i(roundi(at.x/12.),roundi(at.z/12.))): return true
	if not town.cedar or at.x>Street.EDGE+2.: return false
	var index := clampi(roundi((at.x-Street.ORIGIN.x)/Street.STEP.x),0,town.cedar.extensions.size())
	var local := at-Street.ORIGIN-Street.STEP*index
	if absf(local.x)>71.: return false
	var x := Street.address_x(local.x)
	if absf(local.z-Street.street_z(x,0.,index%2==1))<=6.: return true
	var side := 1. if index%2 else -1.
	if absf(local.x-Street.SPUR)<=6. and local.z*side>=-9. and local.z*side<=Street.LOOP: return true
	# Residential loops and sidewalks surround the grass median.
	var along := absf(local.x-Street.SPUR)
	var across := absf(local.z-side*Street.LOOP)
	return along<=60. and across<=24. and (along>=46. or across>=12.)

func surface(body: CharacterBody3D) -> int:
	var at := body.global_position
	if inside(at): return Motion.FIRM
	if at.y<-.18: return Motion.WATER
	if _street(at): return Motion.FIRM
	var p := Vector2(at.x,at.z)
	var cell := Vector2i((p/12.).floor())
	if trails.has(cell):
		var points: PackedVector2Array = trails[cell]
		for i in range(0,points.size(),3):
			# Same positive winding as the baked floor, including shared edges.
			var a := points[i]
			var b := points[i+1]
			var c := points[i+2]
			if (b-a).cross(p-a)>=-.001 and (c-b).cross(p-b)>=-.001 and (a-c).cross(p-c)>=-.001: return Motion.FIRM
	# The surveyed beach tapers from grade down to -0.16 m. Test
	# after the trails so a crossing over a low bank stays rideable.
	if at.y<-.055: return Motion.SAND
	return Motion.GRASS

func at_counter() -> bool:
	return visit != null and not town.town_skating.riding and visit._target() != ""

# Split both the solid fence and each visible rail without editing any
# shared mesh or shape resource used by the standalone preview.
func open_annex(west: StaticBody3D) -> void:
	for piece in west.get_children():
		if piece.name.begins_with("Post"): continue
		var other := piece.duplicate()
		west.add_child(other)
		for part in [piece,other]:
			var span := Vector2(-25.1,-14) if part==piece else Vector2(-11,25.1)
			part.position.z = (span.x+span.y)*.5
			if part is CollisionShape3D:
				part.shape = part.shape.duplicate()
				part.shape.size.z = span.y-span.x
			else:
				part.scale.z = (span.y-span.x)/part.get_aabb().size.z
	west.get_node("Post2").position.z = -14.1
	west.get_node("Post3").position.z = -10.9

func directions(parent: Node3D) -> void:
	sign_post(parent,Vector3(3.6,0,166),0.,"SKATE PARK","BIRCH CROSSING")
	sign_post(parent,Vector3(-3.5,0,42),0.,"<  LAKE TRAIL","LAKE TRAIL  >")
	sign_post(parent,Vector3(-60.2,0,-15.4),-PI/2,"WEST STREET","LAKE TRAIL")
	# Mark a pedestrian strip north of the stair run-up. The warmup
	# turn stays on the flat beside the western end of the practice ramp.
	for z in [-13.65,-11.35]:
		box(parent,Vector3(-44.05,.044,z),Vector3(30.9,.004,.09),"#fff0b8")
	box(parent,Vector3(-27.5,.044,-13.65),Vector3(2.3,.004,.09),"#fff0b8")
	box(parent,Vector3(-28.6,.047,1.75),Vector3(.09,.004,26.2),"#fff0b8")
	box(parent,Vector3(-26.4,.047,.6),Vector3(.09,.004,28.5),"#fff0b8")

func box(parent: Node3D, at: Vector3, size: Vector3, color: String) -> void:
	var node := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color)
	mesh.material = mat
	node.mesh = mesh
	node.position = at
	parent.add_child(node)

func sign_post(parent: Node3D, at: Vector3, yaw: float, front: String, back: String) -> void:
	var post := Node3D.new()
	post.position = at
	post.rotation.y = yaw
	parent.add_child(post)
	box(post,Vector3(0,.9,0),Vector3(.14,1.87,.14),"#86492d")
	box(post,Vector3(0,1.83,0),Vector3(2.64,.64,.14),"#185457")
	box(post,Vector3(0,2.17,0),Vector3(2.72,.075,.19),"#f3ac47")
	for side in [1,-1]:
		var label := Label3D.new()
		label.text = front if side==1 else back
		label.rotation.y = 0. if side==1 else PI
		label.position = Vector3(0,1.83,side*.076)
		label.font_size = 56
		label.pixel_size = .0048
		label.double_sided = false
		label.outline_size = 0
		label.modulate = Color("#fff2d2")
		post.add_child(label)
