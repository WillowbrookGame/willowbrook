extends "res://game/interiors/room_art.gd"

const READING_CHAIR_HEIGHT := 1.30
const INTERIOR := preload("res://game/library/interior_art/library-interior.glb")

# The saved scene still owns every collision, furniture anchor and actor.
func build(_id: String, _profile: Dictionary) -> void:
	var interior := INTERIOR.instantiate() as Node3D
	interior.name = "LibraryInteriorWoodwork"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .87
	for mesh in interior.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = palette
	add_child(interior)
	$LibrarianDesk/Model.hide()
	$LeftReadingRug.hide()
	$RightReadingRug.hide()
	$ExitMat.hide()
	$TownExitSign.hide()
	var joints := StandardMaterial3D.new()
	joints.albedo_color = Color("#99704f")
	joints.roughness = .92
	$Floor.material_override = joints
	for fixture: Node3D in [$LeftBackBookcase, $RightBackBookcase, $LeftSideBookcase, $RightSideBookcase, $LeftReadingChair, $RightReadingChair, $LeftReadingTable, $RightReadingTable]:
		_tone_furniture(fixture.get_node("Model"))
	_sign("CIRCULATION", Vector3(0, .55, .126), .0033)
	_sign("WILLOWBROOK  LIBRARY", Vector3(0, 3.54, -6.94), .0056, 0, Color("#684635"))
	_sign("READING NOOK", Vector3(-8.78, 2.45, 2.5), .0034, PI / 2, Color("#684635"))
	_sign("READING NOOK", Vector3(8.78, 2.45, 2.5), .0034, -PI / 2, Color("#684635"))
	_sign("A little room to read", Vector3(-8.78, 2.15, 2.5), .0028, PI / 2, Color("#684635"))
	_sign("A little room to read", Vector3(8.78, 2.15, 2.5), .0028, -PI / 2, Color("#684635"))
	_register_public_seat($LeftReadingChair, READING_CHAIR_HEIGHT)
	_register_public_seat($RightReadingChair, READING_CHAIR_HEIGHT)
	conversation_actor = $Librarian
	var animations := conversation_actor.find_children("*", "AnimationPlayer", true, false)
	if not animations.is_empty():
		var player := animations[0] as AnimationPlayer
		if player.has_animation("idle"):
			player.play("idle")

func _sign(words: String, at: Vector3, size: float, yaw := 0.0, ink := Color("#fff2d5")) -> void:
	var plate := Label3D.new()
	plate.text = words
	plate.font_size = 49
	plate.pixel_size = size
	plate.modulate = ink
	plate.outline_size = 0
	plate.position = at
	plate.rotation.y = yaw
	add_child(plate)



# Tint only the existing textured model; never recolor category books or move anchors.
func _tone_furniture(model: Node) -> void:
	for part: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in range(part.mesh.get_surface_count()):
			var source := part.get_active_material(surface) as StandardMaterial3D
			if source == null:
				continue
			var tinted := source.duplicate() as StandardMaterial3D
			tinted.albedo_color *= Color("#d6b898")
			part.set_surface_override_material(surface, tinted)
