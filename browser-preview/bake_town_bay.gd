extends SceneTree
## Bake the stationary depth colors and one repeating patch of moving glints.
const OUTPUT := "res://game/town_assets/ferry-waterfront/town_bay.res"
const PERIOD := Vector2(TAU * 2.0 / 0.46, TAU * 11.0 / 2.15)
const BASE := Color(0.85, 0.925, 0.925)
const WIDTH := 384
const HEIGHT := 448


func _initialize() -> void:
	var scene := (load("res://game/town_scenery.tscn") as PackedScene).instantiate()
	var water := scene.get_node("Waterfront/TownBayWater") as MeshInstance3D
	var bounds := water.get_aabb()
	var origin := water.position
	scene.free()
	var mesh := _surface(bounds, origin)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = _glints()
	mesh.surface_set_material(0, material)
	var error := ResourceSaver.save(mesh, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Could not save the bay surface " + error_string(error))
	quit(error)


func _glints() -> Texture2D:
	var image := Image.create(WIDTH, HEIGHT, false, Image.FORMAT_RGB8)
	for y in HEIGHT:
		for x in WIDTH:
			var a := TAU * (x + 0.5) / WIDTH
			var b := TAU * (y + 0.5) / HEIGHT
			# Whole periods keep both wave functions continuous at the tile boundaries.
			var crest := sin(b * 11.0 + sin(a * 2.0) * 1.08)
			var bands := smoothstep(-0.55, 0.3, sin(a * 3.0 + b * 5.0))
			image.set_pixel(x, y, BASE.lerp(Color.WHITE, smoothstep(0.71, 0.99, crest) * bands))
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	return texture


func _surface(bounds: AABB, origin: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Use closely spaced rows only along the small foam band visible from Town.
	var xs := [bounds.position.x]
	for x in range(-90, 91, 2):
		xs.append(float(x))
	xs.append(bounds.end.x)
	var zs := [bounds.position.z + origin.z]
	for step in range(-4, 5):
		zs.append(60.36 + 0.1 * step)
	for z in range(61, 193, 4):
		zs.append(float(z))
	zs.append(bounds.end.z + origin.z)
	for j in zs.size():
		for i in xs.size():
			var x: float = xs[i] + origin.x
			var z: float = zs[j]
			var line := 60.36 + sin(x * 0.35) * 0.16
			if absf(z - 60.36) < 0.41:
				z += line - 60.36
			var sea := Color(0.31, 0.67, 0.67).lerp(Color(0.13, 0.45, 0.58), smoothstep(60.0, 116.0, z))
			var foam := 1.0 - smoothstep(0.05, 0.36, absf(z - line))
			sea = sea.lerp(Color(0.78, 0.94, 0.91), foam * 0.55)
			sea = sea.lerp(Color(0.65, 0.81, 0.84), smoothstep(97.0, 192.0, z))
			st.set_color(sea / BASE)
			st.set_uv(Vector2(x, z) / PERIOD)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(xs[i], 0.0, z - origin.z))
			if i > 0 and j > 0:
				var k := j * xs.size() + i
				var prev := k - xs.size()
				for index in [prev - 1, prev, k, prev - 1, k, k - 1]:
					st.add_index(index)
	return st.commit()
