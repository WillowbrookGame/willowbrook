extends "res://game/bank/test_bank_room.gd"

func _check_layout(map: Node3D, room: Node3D) -> bool:
	if not super._check_layout(map, room): return false
	if not expect(room.art.get_node("ExitDoor") is StaticBody3D, "Exit door has no camera guard"): return false
	if not expect(room.art.has_node("LobbyArt") and room.coins.has_node("WalnutCounter"), "Bank lobby or coin artwork missing"): return false
	var previous: Vector3 = map.player.position
	for depth in [5.5,6.55]:
		map.player.position = Vector3(0,.045,depth)
		for pitch in [.10,.38,.78]:
			for step in 13:
				map.look_yaw = TAU * step / 13.0
				map.look_pitch = pitch
				map.camera_distance = 0.0
				map._update_camera()
				if not expect(map.camera.global_position.z < 6.86, "Bank door camera clipped"): return false
	map.player.position = previous
	return true
