extends SceneTree
## Offline bake of Town's static waterfront material. Keep the moving water independent.
const SOURCE := "res://game/town_assets/beach-snapshot-backdrop/beach-from-town.png"
const OUTPUT := "res://game/town_assets/ferry-waterfront/town_beach.res"
const TOP := 0.38
const HEIGHT := 0.42
const HAZE := Color(0.44, 0.62, 0.67)


func _initialize() -> void:
	var source := Image.new()
	if source.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE)) != OK:
		push_error("Missing guest beach capture")
		quit(1)
		return
	source.convert(Image.FORMAT_RGBA8)
	source.fix_alpha_edges()
	# Retain the original texel grid with one extra row for linear filtering at each edge.
	var size := source.get_size()
	var start := floori(size.y * TOP) - 1
	var rows := ceili(size.y * (TOP + HEIGHT)) + 1 - start
	var band := source.get_region(Rect2i(0, start, size.x, rows))
	for y in rows:
		var v := ((start + y + 0.5) / size.y - TOP) / HEIGHT
		var vertical := smoothstep(0.0, 0.12, v) * (1.0 - smoothstep(0.72, 1.0, v))
		for x in size.x:
			var u := (x + 0.5) / size.x
			var horizontal := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.88, 1.0, u))
			var sample := band.get_pixel(x, y)
			var tinted := sample.lerp(HAZE, 0.18)
			tinted.a = sample.a * horizontal * vertical
			band.set_pixel(x, y, tinted)
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Match Town's existing double-sided Label3D material. The quad's vertex color is white.
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.texture_repeat = false
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	texture.create_from_image(band, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	material.albedo_texture = texture
	material.uv1_scale.y = size.y * HEIGHT / rows
	material.uv1_offset.y = (size.y * TOP - start) / rows
	var error := ResourceSaver.save(material, OUTPUT, ResourceSaver.FLAG_COMPRESS)
	if error != OK:
		push_error("Beach material bake failed with " + error_string(error))
	quit(error)
