extends RefCounted
## Replace only the old Town pond. The ferry lives in a separate node.
const ART := preload("res://game/pond/willow-pond.glb")
const RIPPLE := preload("res://game/pond/pond_water.gdshader")
const SPEC_PATH := "res://game/pond/pond-shape.json"

static func install(existing: Node3D) -> void:
	# Keep the original authored scene intact as a layout reference. Remove
	# its visuals and old cross-shaped collision only from this runtime scene.
	for child in existing.get_children():
		if child is Node3D:
			child.hide()
			child.process_mode = Node.PROCESS_MODE_DISABLED
		child.queue_free()
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SPEC_PATH))
	var center: Array = spec.center
	var pond := ART.instantiate() as Node3D
	pond.name = "WillowPondBlender"
	existing.add_child(pond)
	pond.position = Vector3(center[0],0.0,center[1])
	pond.rotation_degrees.y = float(spec.get("rotationDegrees",0.0))
	var water := pond.find_child("PondWaterSurface",true,false) as MeshInstance3D
	if water != null:
		if OS.has_feature("web"):
			_install_web_water(water)
		else:
			var material := ShaderMaterial.new()
			material.shader = RIPPLE
			water.material_override = material
		water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var boundary := StaticBody3D.new()
	boundary.name = "PondWaterBoundary"
	pond.add_child(boundary)
	var collision := CollisionPolygon3D.new()
	collision.name = "FollowShore"
	collision.rotation.x = -PI/2
	collision.position.y = .47
	collision.depth = 1.02
	var points := PackedVector2Array()
	for point: Array in spec.edge:
		points.append(Vector2(point[0],-point[1])*.956)
	collision.polygon = points
	boundary.add_child(collision)


static func _install_web_water(water: MeshInstance3D) -> void:
	# Reuse Town's standard two-sided material instead of compiling a pond shader mid-turn.
	water.mesh = load("res://game/pond/pond_water_web.res")
	var material := water.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	water.material_override = material
	var tile := material.uv1_scale
	var columns := roundi(1.0 / tile.x)
	var frames := columns * roundi(1.0 / tile.y)
	var advance := func(position: float) -> void:
		var frame := int(position) % frames
		@warning_ignore("integer_division")
		var offset := Vector3(frame % columns, frame / columns, 0) * tile
		if material.uv1_offset != offset:
			material.uv1_offset = offset
	water.create_tween().set_loops().tween_method(advance, 0.0, float(frames), 16.0)
