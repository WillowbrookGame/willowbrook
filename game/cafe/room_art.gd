extends "res://game/interiors/room_art.gd"

const CHAIR_HEIGHT := 1.05
const INTERIOR := preload("res://game/cafe/interior_art/cafe-interior.glb")
const PLANT_POT := preload("res://game/nursery/art/terracotta-pot.glb")
const PLANT_FLOWERS := preload("res://game/nursery/art/red-flower.glb")
const TABLES := ["BackLeft", "FrontLeft", "BackRight", "FrontRight"]
const CHAIRS := ["BackLeftOuterChair", "BackLeftInnerChair", "FrontLeftOuterChair", "FrontLeftInnerChair", "BackRightInnerChair", "BackRightOuterChair", "FrontRightInnerChair", "FrontRightOuterChair"]

func build(_id: String, _profile: Dictionary) -> void:
	var kit := INTERIOR.instantiate() as Node3D
	var tint := StandardMaterial3D.new()
	tint.vertex_color_use_as_albedo = true
	tint.roughness = .88
	var room_finish := Node3D.new()
	room_finish.name = "SunnyCafeInterior"
	add_child(room_finish)
	for part: String in ["CeramicFloor","RoomFinish","ServiceTile"]:
		var piece := _add_mesh(kit,part,room_finish,tint)
		if part == "ServiceTile":
			# The kitchen keeps its original counter and every authored cooking anchor.
			piece.position = Vector3(-6.18,0,-3.18)
	$Floor.material_override = _paint("#ad9074")
	for wall: MeshInstance3D in [$BackWall,$LeftWall,$RightWall,$LeftFrontWall,$RightFrontWall,$DoorLintel]:
		wall.material_override = _paint("#eee0c4")
	$ExitMat.hide()
	$TownExitSign.hide()
	$MenuBoard.hide()
	# Existing exit prompt and Town return are unaffected by closing the opening.
	_solid("SunnyCafeClosedDoor",Vector3(0,1.61,7.02),Vector3(2.95,3.22,.26))
	_solid("BaristaCounterCollision",Vector3(4.5,.386,-4.36),Vector3(2.78,.772,.55))
	_label("SUNNY CAFÉ",Vector3(4.13,3.171,-6.792),.009)
	_label("GRILLED CHEESE     •     TOMATO SOUP",Vector3(4.13,2.64,-6.791),.0042)
	_label("FRESH LEMONADE",Vector3(4.13,2.42,-6.791),.0044)
	_label("ORDER HERE",Vector3(4.5,.515,-4.069),.0040)
	for prefix: String in TABLES:
		var table := get_node(prefix+"Table") as Node3D
		table.get_node("Model").hide()
		table.get_node(prefix+"Coffee").hide()
		table.get_node(prefix+"Pastry").hide()
		_add_mesh(kit,"CafeTable",table,tint)
	for chair_name: String in CHAIRS:
		var chair := get_node(chair_name) as Node3D
		chair.get_node("Model").hide()
		_add_mesh(kit,"Booth",chair,tint)
		_register_public_seat(chair,CHAIR_HEIGHT)
	kit.free()
	_place_flowers($LeftPlant,-.35)
	_place_flowers($RightPlant,1.12)
	conversation_actor = $Barista
	var animations := conversation_actor.find_children("*","AnimationPlayer",true,false)
	if not animations.is_empty():
		var player := animations[0] as AnimationPlayer
		if player.has_animation("idle"):
			player.play("idle")

func _add_mesh(kit: Node3D, key: String, parent: Node3D, palette: StandardMaterial3D) -> MeshInstance3D:
	var prototype := kit.find_child(key,true,false) as MeshInstance3D
	assert(prototype != null,"Blender Café interior is missing " + key)
	var result := MeshInstance3D.new()
	result.name = key
	result.mesh = prototype.mesh
	result.material_override = palette
	parent.add_child(result)
	result.transform = prototype.transform
	return result

func _paint(color: String) -> StandardMaterial3D:
	var base := StandardMaterial3D.new()
	base.albedo_color = Color(color)
	base.roughness = .9
	return base

func _solid(key: String, at: Vector3, dimensions: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = key
	body.position = at
	body.collision_layer = 3
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = dimensions
	var volume := CollisionShape3D.new()
	volume.shape = shape
	body.add_child(volume)
	add_child(body)

func _label(copy: String, at: Vector3, size: float) -> void:
	var plaque := Label3D.new()
	plaque.text = copy
	plaque.position = at
	plaque.pixel_size = size
	plaque.modulate = Color("#fff0ce")
	plaque.font_size = 52
	plaque.outline_size = 0
	add_child(plaque)

func _place_flowers(holder: Node3D, yaw: float) -> void:
	holder.get_node("Model").hide()
	var pot := PLANT_POT.instantiate() as Node3D
	var flowers := PLANT_FLOWERS.instantiate() as Node3D
	pot.scale = Vector3.ONE*2.12
	flowers.scale = pot.scale
	flowers.position.y = .322
	flowers.rotation.y = yaw
	holder.add_child(pot)
	holder.add_child(flowers)
