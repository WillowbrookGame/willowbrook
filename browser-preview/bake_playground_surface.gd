extends SceneTree
## Run from the project root with --headless --script res://browser-preview/bake_playground_surface.gd.
## The face of the Town playground box is 21 x 16 m. Two texels cover each speckle cell.
const OUTPUT := "res://game/activities/playground_art/playground_surface.png"
const SIZE := Vector2(21, 16)
const TEXELS_PER_METER := 50
const BASE := Vector3(0.55, 0.45, 0.32)
const BORDER := Vector3(0.32, 0.34, 0.22)


func _initialize() -> void:
	var size := Vector2i(SIZE * TEXELS_PER_METER)
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGB8)
	for y in size.y:
		for x in size.x:
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) / TEXELS_PER_METER - SIZE * 0.5
			var color := _surface(p)
			image.set_pixel(x, y, Color(color.x, color.y, color.z))
	var error := image.save_png(OUTPUT)
	if error != OK:
		push_error("Playground bake failed with " + error_string(error))
	quit(error)


func _pad(p: Vector2, center: Vector2, span: Vector2, radius: float) -> float:
	var edge := (p - center).abs() - span + Vector2.ONE * radius
	var distance := edge.max(Vector2.ZERO).length() + minf(maxf(edge.x, edge.y), 0.0) - radius
	return 1.0 - smoothstep(-0.055, 0.055, distance)


func _surface(p: Vector2) -> Vector3:
	var slide := _pad(p, Vector2(-4.85, -1.37), Vector2(1.86, 3.35), 0.88)
	var swing := _pad(p, Vector2(3, -3), Vector2(2.85, 2.68), 1.18)
	var seesaw := _pad(p, Vector2(-4, 5), Vector2(1.35, 2.40), 0.83)
	var color := BASE.lerp(Vector3(0.295, 0.43, 0.375), slide)
	color = color.lerp(Vector3(0.37, 0.48, 0.37), swing)
	color = color.lerp(Vector3(0.58, 0.37, 0.26), seesaw)
	var edge := minf(10.5 - absf(p.x), 8.0 - absf(p.y))
	var border := smoothstep(0.04, 0.075, edge) - smoothstep(0.17, 0.205, edge)
	color = color.lerp(BORDER, border * 0.77)
	var cell := (p * 25.0).floor()
	var noise := sin(cell.dot(Vector2(13.71, 78.23))) * 43758.5453
	return color + Vector3.ONE * ((noise - floorf(noise) - 0.5) * 0.034)
