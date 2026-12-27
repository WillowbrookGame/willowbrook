extends SceneTree
## Validate the Web surface in an isolated scene without opening a player profile.
const ART := preload("res://game/town_assets/ferry-waterfront/ferry_waterfront_art.gd")
const SCENE := preload("res://game/town_scenery.tscn")


func _initialize() -> void:
	_check.call_deferred()


func _check() -> void:
	var scene := SCENE.instantiate()
	var water := scene.get_node("Waterfront/TownBayWater") as MeshInstance3D
	var original := water.get_aabb()
	root.add_child(scene)
	ART._install_web_bay(water)
	var mat := water.material_override as StandardMaterial3D
	# ArrayMesh gives flat bounds a tiny Y extent. Check actual heights below.
	var bounds := water.get_aabb()
	var same_area := bounds.position.is_equal_approx(original.position) and bounds.size.x == original.size.x and bounds.size.z == original.size.z
	if mat == null or mat.albedo_texture == null or not mat.texture_repeat or not same_area:
		push_error("Web surface must match the original bay footprint and tile")
		quit(1)
		return
	var arrays := water.mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_VERTEX].size() != arrays[Mesh.ARRAY_COLOR].size() or arrays[Mesh.ARRAY_TEX_UV].is_empty():
		push_error("Missing water color or wave coordinates")
		quit(1)
		return
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		if not is_zero_approx(p.y):
			push_error("Bay elevation changed")
			quit(1)
			return
	var first := mat.uv1_offset
	await create_timer(0.2).timeout
	if mat.uv1_offset == first:
		push_error("Bay highlights stopped moving")
		quit(1)
		return
	print("PASS Web bay surface, colors and moving highlights.")
	scene.queue_free()
	quit(0)
