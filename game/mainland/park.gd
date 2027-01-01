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
var prepared := []

func setup(host: Node3D, origin: Vector2, patch: StaticBody3D, water: ShaderMaterial) -> void:
	name = "BirchSkatePark"
	town = host
	# Lift the existing grass by 15 mm to clear the continuous terrain.
	position = Vector3(origin.x,.015,origin.y)
	infill = patch
	layer = patch.collision_layer
	mask = patch.collision_mask
	water.set_shader_parameter("dry_pool",origin+Vector2(45,0))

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
	if distance > 245.:
		prepared.clear()
		return
	# One dependency per tick on the approach. Main-thread loading also
	# works with the single-thread renderer. A direct spawn needs the
	# full floor before the next movement step.
	const PARTS := [LAYOUT, ART, VISIT]
	while prepared.size() < PARTS.size():
		prepared.append(load(PARTS[prepared.size()]))
		if distance > 80.: return
	var scene: PackedScene = prepared[0]
	var art = prepared[1]
	var visitor = prepared[2]
	prepared.clear()
	if not scene or not art or not visitor:
		push_error("Cannot load Birch skate park")
		set_physics_process(false)
		return
	courts = Node3D.new()
	courts.name = "Courts"
	var layout := scene.instantiate()
	layout.get_node("Boundary/PreviewPathEnd").free()
	open_annex(layout.get_node("StreetAnnex/Boundary/West"))
	courts.add_child(layout)
	add_child(courts)
	art.apply(courts,true)
	directions()
	var layer_ui := CanvasLayer.new()
	layer_ui.name = "QuestHUD"
	layer_ui.layer = 25
	courts.add_child(layer_ui)
	visit = visitor.new()
	courts.add_child(visit)
	visit.setup(courts,town)
	patch_floor(false)

func patch_floor(enabled: bool) -> void:
	infill.visible = enabled
	infill.collision_layer = layer if enabled else 0
	infill.collision_mask = mask if enabled else 0

func in_pool(point: Vector3) -> bool:
	var local := to_local(point)
	return courts != null and local.y >= -4. and BASIN.has_point(Vector2(local.x,local.z))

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

func directions() -> void:
	sign_post(Vector3(3.6,0,166),0.,"SKATE PARK","BIRCH CROSSING")
	sign_post(Vector3(-3.5,0,42),0.,"<  LAKE TRAIL","LAKE TRAIL  >")
	sign_post(Vector3(-60.2,0,-15.4),-PI/2,"WEST STREET","LAKE TRAIL")
	# Mark a pedestrian strip north of the stair run-up. The warmup
	# turn stays on the flat beside the western end of the practice ramp.
	for z in [-13.65,-11.35]:
		box(courts,Vector3(-44.05,.044,z),Vector3(30.9,.004,.09),"#fff0b8")
	box(courts,Vector3(-27.5,.044,-13.65),Vector3(2.3,.004,.09),"#fff0b8")
	box(courts,Vector3(-28.6,.047,1.75),Vector3(.09,.004,26.2),"#fff0b8")
	box(courts,Vector3(-26.4,.047,.6),Vector3(.09,.004,28.5),"#fff0b8")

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

func sign_post(at: Vector3, yaw: float, front: String, back: String) -> void:
	var post := Node3D.new()
	post.position = at
	post.rotation.y = yaw
	courts.add_child(post)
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
