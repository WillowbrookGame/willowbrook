extends "res://game/interiors/room_art.gd"

# The saved layout owns placement and collision. Keep live behavior here.
func build(_id: String, _profile: Dictionary) -> void:
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .88
	for mesh: MeshInstance3D in $LobbyArt.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = palette
	for seat: Node3D in [$WaitingChairNear, $WaitingChairFar]:
		for mesh: MeshInstance3D in seat.find_children("*", "MeshInstance3D", true, false):
			for surface in range(mesh.mesh.get_surface_count()):
				var source := mesh.get_active_material(surface) as StandardMaterial3D
				if source == null: continue
				var material := source.duplicate() as StandardMaterial3D
				material.albedo_color *= Color("#aab99d")
				mesh.set_surface_override_material(surface, material)
	_register_public_seat($WaitingChairNear, 1.18)
	_register_public_seat($WaitingChairFar, 1.18)
	conversation_actor = $Teller
	var animations := conversation_actor.find_children("*", "AnimationPlayer", true, false)
	if not animations.is_empty():
		var player := animations[0] as AnimationPlayer
		if player.has_animation("idle"):
			player.play("idle")
