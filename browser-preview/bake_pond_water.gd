extends SceneTree
## Run offline with --headless --script res://browser-preview/bake_pond_water.gd.
const ART := preload("res://game/pond/willow-pond.glb")
const OUTPUT := "res://game/pond/pond_water_web.res"
const GRID := Vector2i(12, 8)
const TILE := Vector2i(96, 84)
const SPAN := Vector2(9.3, 8.2)


func _initialize() -> void:
	var pond := ART.instantiate()
	var water := pond.find_child("PondWaterSurface", true, false) as MeshInstance3D
	var arrays := water.mesh.surface_get_arrays(0)
	pond.free()
	# Preserve the original shoreline and normals. Map local XZ into one padded tile.
	var uv := PackedVector2Array()
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		var point := Vector2(p.x, p.z) / SPAN + Vector2(0.5, 0.5)
		if not Rect2(Vector2.ZERO, Vector2.ONE).grow(-0.01).has_point(point):
			push_error("Pond has outgrown the texture padding")
			quit(1)
			return
		uv.append(point)
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var atlas := Image.create(GRID.x * TILE.x, GRID.y * TILE.y, false, Image.FORMAT_RGB8)
	for i in GRID.x * GRID.y:
		@warning_ignore("integer_division")
		var corner := Vector2i(i % GRID.x, i / GRID.x) * TILE
		var phase := TAU * i / (GRID.x * GRID.y)
		for y in TILE.y:
			for x in TILE.x:
				var p := ((Vector2(x, y) + Vector2(0.5, 0.5)) / Vector2(TILE) - Vector2(0.5, 0.5)) * SPAN
				atlas.set_pixel(corner.x + x, corner.y + y, _water(p, phase))
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(atlas, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	var material := StandardMaterial3D.new()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.roughness = 0.32
	material.metallic_specular = 0.27
	material.albedo_texture = texture
	material.uv1_scale = Vector3(1.0 / GRID.x, 1.0 / GRID.y, 1.0)
	surface.surface_set_material(0, material)
	var error := ResourceSaver.save(surface, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not bake pond water " + error_string(error))
	quit(error)


func _water(p: Vector2, phase: float) -> Color:
	# Match pond_water.gdshader with whole wave cycles so the loop joins smoothly.
	var edge := smoothstep(0.48, 1.0, (p / Vector2(4.45, 3.7)).length())
	var wave := sin(4.7 * p.x + 5.1 * p.y - 2.0 * phase + sin(p.y * 4.0 + phase))
	var cross_wave := sin(9.5 * p.y - 2.4 * p.x + 2.0 * phase + cos(p.x * 1.7))
	var shimmer := smoothstep(1.05, 1.9, wave + cross_wave) * 0.07
	var base := Color(0.11, 0.39, 0.36).lerp(Color(0.27, 0.55, 0.43), edge)
	return base + Color(0.6, 0.85, 0.8, 0.0) * shimmer
