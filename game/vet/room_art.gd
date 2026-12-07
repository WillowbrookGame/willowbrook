extends "res://game/interiors/room_art.gd"

const SHELL := preload("res://game/vet/interior_art/vet-shell.glb")
const RECEPTION := preload("res://game/vet/interior_art/vet-reception.glb")
const CHAIR := preload("res://game/vet/interior_art/vet-waiting-chair.glb")
const CABINET := preload("res://game/vet/interior_art/vet-supply-cabinet.glb")
const POT := preload("res://game/nursery/art/terracotta-pot.glb")
const FLOWER := preload("res://game/nursery/art/red-flower.glb")

var _palette: StandardMaterial3D

func _mount(holder: Node3D, scene: PackedScene) -> void:
	var fixture := scene.instantiate()
	for mesh: MeshInstance3D in fixture.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = _palette
	holder.add_child(fixture)

func _swap(holder: Node3D, scene: PackedScene) -> void:
	holder.get_node("Model").hide()
	_mount(holder, scene)

func _plant(holder: Node3D) -> void:
	holder.get_node('Model').hide()
	holder.add_child(POT.instantiate())
	var pot := holder.get_child(-1) as Node3D
	pot.scale *= 2.05
	var bloom := FLOWER.instantiate() as Node3D
	holder.add_child(bloom)
	bloom.position.y = .31
	bloom.scale *= 2.05

func _sign(words: String, center: Vector3) -> void:
	var sign := Label3D.new()
	sign.text = words
	sign.font_size = 63
	sign.pixel_size = .0055
	sign.outline_size = 0
	sign.shaded = false
	sign.modulate = Color("#fff4da")
	add_child(sign)
	sign.position = center

func build(_id: String, _profile: Dictionary) -> void:
	# Keep the authored collisions and every treatment anchor. Replace render nodes only.
	for path in ["Floor", "BackWall", "SideWall", "FrontWall", "@MeshInstance3D@12",
			"@MeshInstance3D@15", "DoorLintel", "Glass", "WindowCross",
			"@MeshInstance3D@20", "ExitMat", "ExitArrow", "ExitArrowTip",
			"TownExitSign", "ReceptionScreen", "ReceptionKeyboard"]:
		(get_node(path) as Node3D).hide()
	_palette = StandardMaterial3D.new()
	_palette.vertex_color_use_as_albedo = true
	_palette.roughness = .87
	_mount(self, SHELL)
	_swap($ReceptionDesk, RECEPTION)
	var desk_box: CollisionShape3D = $ReceptionDesk/SolidBody/BoxCollision
	desk_box.shape = BoxShape3D.new()
	(desk_box.shape as BoxShape3D).size = Vector3(3, .80, 1.1)
	desk_box.position.y = .40

	for seat: Node3D in [$WaitingChairNear, $WaitingChairFar]:
		_swap(seat, CHAIR)
		_register_public_seat(seat, 1.18)
	for cupboard: Node3D in [$LeftBookcase, $RightBookcase]:
		_swap(cupboard, CABINET)
		var shape: CollisionShape3D = cupboard.get_node("SolidBody/BoxCollision")
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3(2.40, 2.13, .90)
		shape.position.y = 1.065
	_plant($LeftPlant)
	_plant($RightPlant)

	# Flush wall plaques. Use unshaded lettering for consistent contrast.
	_sign("CHECK IN", Vector3(0, 3.40, -6.788))
	_sign("PET CARE", Vector3(6.37, 3.40, -6.788))

	# The door is interactive through the base room's existing exit prompt.
	# Close the doorway physically while keeping the exit prompt on the room side.
	var door_guard := StaticBody3D.new()
	door_guard.name = "ExitCameraGuard"
	door_guard.collision_layer = 3
	door_guard.collision_mask = 0
	add_child(door_guard)
	door_guard.position = Vector3(0, 1.60, 7.035)
	var barrier := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.06, 3.22, .26)
	barrier.shape = shape
	door_guard.add_child(barrier)

	conversation_actor = $VetActor
	var animations := conversation_actor.find_children("*", "AnimationPlayer", true, false)
	if not animations.is_empty():
		var player := animations[0] as AnimationPlayer
		if player.has_animation("idle"):
			player.play("idle")
