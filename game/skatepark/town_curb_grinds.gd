extends RefCounted
## Raised sidewalk lips from the stock road meshes, in tile-local XZ coordinates.
## The vertical faces on the OUTSIDE of a tile are mesh seams, not skate edges.
const CURB_Y := 0.02
const GROUP := &"skate_grind_rail"
const SHAPES := {
	"road-straight": [
		Vector4(-0.5, -0.4, 0.5, -0.4), Vector4(-0.5, 0.4, 0.5, 0.4),
	],
	"road-intersection": [
		Vector4(-0.5, -0.4, 0.5, -0.4),
		Vector4(-0.5, 0.4, -0.4, 0.4), Vector4(-0.4, 0.4, -0.4, 0.5),
		Vector4(0.4, 0.4, 0.5, 0.4), Vector4(0.4, 0.4, 0.4, 0.5),
	],
	"road-crossroad": [
		Vector4(-0.5, -0.4, -0.4, -0.4), Vector4(-0.4, -0.5, -0.4, -0.4),
		Vector4(0.4, -0.4, 0.5, -0.4), Vector4(0.4, -0.5, 0.4, -0.4),
		Vector4(-0.5, 0.4, -0.4, 0.4), Vector4(-0.4, 0.4, -0.4, 0.5),
		Vector4(0.4, 0.4, 0.5, 0.4), Vector4(0.4, 0.4, 0.4, 0.5),
	],
	"road-bend-square": [
		Vector4(-0.5, -0.4, 0.4, -0.4), Vector4(0.4, -0.4, 0.4, 0.5),
		Vector4(-0.5, 0.4, -0.4, 0.4), Vector4(-0.4, 0.4, -0.4, 0.5),
	],
}

static func install(roads: Node3D, gaps: Array[Rect2]) -> void:
	var lanes := {}
	for tile: Node3D in roads.get_children():
		var asset := tile.scene_file_path.get_file().get_basename()
		for segment: Vector4 in SHAPES.get(asset, []):
			var a := tile.to_global(Vector3(segment.x, CURB_Y, segment.y)).snapped(Vector3.ONE * 0.001)
			var b := tile.to_global(Vector3(segment.z, CURB_Y, segment.w)).snapped(Vector3.ONE * 0.001)
			var along_x := is_equal_approx(a.z, b.z)
			if not along_x and not is_equal_approx(a.x, b.x):
				continue
			var line := Vector3(1.0 if along_x else 0.0, a.z if along_x else a.x, a.y)
			if not lanes.has(line):
				lanes[line] = []
			var from := a.x if along_x else a.z
			var to := b.x if along_x else b.z
			lanes[line].append(Vector2(minf(from, to), maxf(from, to)))
	var paths := Node3D.new()
	paths.name = "CurbGrinds"
	roads.add_child(paths)
	for line: Vector3 in lanes:
		var ranges: Array = lanes[line]
		ranges.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
		var span: Vector2 = ranges.front()
		for i in range(1, ranges.size()):
			var next: Vector2 = ranges[i]
			if next.x <= span.y + 0.002:
				span.y = maxf(span.y, next.y)
			else:
				_emit_with_gaps(paths, line, span, gaps)
				span = next
		_emit_with_gaps(paths, line, span, gaps)

static func _emit_with_gaps(paths: Node3D, line: Vector3, span: Vector2, gaps: Array[Rect2]) -> void:
	var along_x := line.x > 0.5
	var open_segments: Array[Vector2] = [span]
	for gap in gaps:
		var fixed_left := gap.position.y if along_x else gap.position.x
		var fixed_right := gap.end.y if along_x else gap.end.x
		if line.y < fixed_left or line.y > fixed_right:
			continue
		var from := gap.position.x if along_x else gap.position.y
		var to := gap.end.x if along_x else gap.end.y
		var kept: Array[Vector2] = []
		for run in open_segments:
			if to <= run.x or from >= run.y:
				kept.append(run)
			else:
				if from > run.x:
					kept.append(Vector2(run.x, from))
				if to < run.y:
					kept.append(Vector2(to, run.y))
		open_segments = kept
	for run in open_segments:
		if run.y - run.x < 0.8:
			continue
		var rail := Node3D.new()
		rail.name = "StreetCurb%d" % (paths.get_child_count() + 1)
		rail.add_to_group(GROUP)
		rail.set_meta("grind_catch_width", 0.48)
		paths.add_child(rail)
		for i in 2:
			var at := run[i]
			var marker := Marker3D.new()
			marker.name = "GrindStart" if i == 0 else "GrindEnd"
			rail.add_child(marker)
			marker.global_position = Vector3(at, line.z, line.y) if along_x else Vector3(line.y, line.z, at)
