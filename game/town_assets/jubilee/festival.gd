extends Node3D
## Town-only decoration. No input, extra lights or save state.
const ART := preload("res://game/town_assets/jubilee/festival.glb")
const SONG := preload("res://game/town_assets/jubilee/music_walk.gd")

var _kit: Dictionary[String, Mesh] = {}
var _paint := StandardMaterial3D.new()
var _sky_paint: StandardMaterial3D
var _balloon_paint: StandardMaterial3D
var _floaters: Array[Node3D] = []
var _heights: Array[float] = []
var skyhill_backdrop: MeshInstance3D
var camp_backdrop: MeshInstance3D
var airfield_backdrop: MeshInstance3D
var cedar_backdrop: MeshInstance3D
var west_backdrops: Array[MeshInstance3D] = []
var trail_backdrop: MeshInstance3D
var _clock := 0.0
var _lift := 0.0
var _prior_msaa: Viewport.MSAA


func install(town: Node3D, scenery: Node3D) -> void:
	_prior_msaa = get_viewport().msaa_3d
	if OS.has_feature("pc") and not OS.has_feature("web") and _prior_msaa == Viewport.MSAA_DISABLED:
		get_viewport().msaa_3d = Viewport.MSAA_2X
	var kit := ART.instantiate()
	for piece: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		_kit[piece.name] = piece.mesh
	kit.free()
	_paint.vertex_color_use_as_albedo = true
	_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	_paint.roughness = .96
	_sky_paint = _paint.duplicate()
	_sky_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sky_paint.disable_fog = true
	if town.lite_graphics:
		_balloon_paint = _sky_paint
	else:
		_balloon_paint = _paint.duplicate()
		_balloon_paint.disable_fog = true
		_balloon_paint.emission_enabled = true
		_balloon_paint.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		_balloon_paint.emission = Color(.22, .22, .22)
	_landscape(scenery)
	_skyline()
	# Leave room for a car's outer corner to swing past the arcade intersection.
	for z in [.10, -29.5, 19.0]:
		var gateway := _piece("Garland", Vector3(0, 0, z))
		for x in [-6.56, 6.56]:
			_post(gateway, x, .115, 5.0)
	var song := SONG.new()
	song.name = "MusicWalk"
	add_child(song)
	song.install(town, _kit, _sky_paint)
	song.song_finished.connect(_lift_balloons)


func _exit_tree() -> void:
	get_viewport().msaa_3d = _prior_msaa


func _piece(id: String, at: Vector3, size := 1.0, yaw := 0.0) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.name = id
	piece.mesh = _kit[id]
	piece.material_override = _paint
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.position = at
	piece.rotation.y = yaw
	piece.scale = Vector3.ONE * size
	add_child(piece)
	return piece


func _skyline() -> void:
	for i in 16:
		var angle := TAU * i/16.0
		var pos := Vector3(sin(angle)*127, 24 + i*7 % 15, cos(angle)*121)
		_piece("Cloud", pos, 7 + i*11 % 10, angle)
	for i in [-2, -1, 0, 1, 2]:
		var row := _piece("Forest", Vector3(44*i, 0, -71))
		if i == -1: airfield_backdrop = row
		if i == -2: cedar_backdrop = row
	for side in [-1, 1]:
		for z in [-45, -1, 43]:
			var trees := _piece("Forest", Vector3(87*side, 0, z), 1.0, side*PI/2)
			if side == -1 and z != 43: west_backdrops.append(trees)
			if side == 1 and z == -1: trail_backdrop = trees
			if side == 1 and z == -45: camp_backdrop = trees
			if side == 1 and z == 43: skyhill_backdrop = trees
	_balloon("Pippin", Vector3(5.75, 13.75, -49), 4.45, -.23)
	_balloon("Sorbet", Vector3(-15, 17.5, -67), 4.55, 0)
	_balloon("SeaGlass", Vector3(40, 15.4, -62), 4.1, 0)
	_balloon("SeaGlass", Vector3(-46, 18, 61), 5.2, 0)
	_balloon("Sorbet", Vector3(28, 15, 63), 4.2, 0)


func _balloon(id: String, at: Vector3, size: float, yaw: float) -> void:
	var balloon := _piece(id, at, size, yaw)
	balloon.material_override = _balloon_paint
	_floaters.append(balloon)
	_heights.append(at.y)


func _lift_balloons() -> void:
	var lift := create_tween().set_trans(Tween.TRANS_SINE)
	lift.tween_property(self, "_lift", 6.5, 1.25)
	lift.tween_interval(6)
	lift.tween_property(self, "_lift", 0, 2.0)


func _process(delta: float) -> void:
	_clock += delta
	for i in _floaters.size():
		var balloon := _floaters[i]
		balloon.position.y = _heights[i] + _lift + sin(_clock*.54 + i*2.4)*.56
		balloon.rotation.z = .042*sin(_clock*.36 + i*3.2)


func _landscape(scenery: Node3D) -> void:
	var ground := scenery.get_node("Ground") as MeshInstance3D
	var turf := StandardMaterial3D.new()
	turf.albedo_color = Color("#60a748")
	turf.roughness = 1
	ground.material_override = turf
	for tree in [13, 14, 15, 18, 27, 31, 34, 38, 40, 41, 42, 43]:
		var anchor := scenery.get_node_or_null("Trees/Tree_%d" % tree) as Node3D
		# A designer can remove or rename one tree without losing the rest of the orchard.
		if anchor == null or not anchor.has_node("Art"): continue
		anchor.get_node("Art").hide()
		if anchor.has_node("VillageGreenTree"):
			anchor.get_node("VillageGreenTree").hide()
		var fruit := _piece("Peach" if tree in [14, 27, 34, 38, 41, 43] else "Pear",
			Vector3.ZERO, .82 + .09 * (tree % 4), tree*.74)
		fruit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		fruit.reparent(anchor, false)
	# Plant the empty end of each home lot, opposite the driveway.
	for side in [-1, 1]:
		for row in [-1, 0, 1]:
			var x: float = side*43.3
			var tree := _piece("Peach" if row == side else "Pear", Vector3(x, 0, row*24-3.6),
				.91, row*PI/2)
			tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			_post(tree, 0, .31, 2.7)
			_bed(x, row*24, PI/2)
			_bed(x, row*24+3.6, PI/2)
		for z in [-26, -20, 22, 26, 2]:
			if side == 1 and z < 0: continue # Playable mowing lawn.
			_bed(side*7.1, z, PI/2)
		_bed(side*8.8, -4.5, 0)
		if side == -1:
			_bed(-10.3, -1.5, PI/2)
		_bed(side*5.9, -43.4, 0)
		_bed(side*10.8, 29, 0)
		_bed(side*24, 43.2, 0)
	for pos in [Vector2(-11, -45), Vector2(-27, -44), Vector2(-24, -28.6),
			Vector2(-9.1, 43.2), Vector2(-.9, 43.2), Vector2(33, 47), Vector2(60, -45)]:
		if pos == Vector2(-24,-28.6) and scenery.get_parent().has_meta("walk_library"):
			pos.x = -26
		_bed(pos.x, pos.y, 0)


func _post(piece: Node3D, x: float, radius: float, height: float) -> void:
	var trunk := StaticBody3D.new()
	var cylinder := CylinderShape3D.new()
	cylinder.radius = radius
	cylinder.height = height
	var collision := CollisionShape3D.new()
	collision.shape = cylinder
	trunk.add_child(collision)
	# Keep physics independent of the art scale.
	add_child(trunk)
	trunk.position = piece.position + Vector3(x, height*.5, 0)


func _bed(x: float, z: float, yaw: float) -> void:
	_piece("Blossoms", Vector3(x, 0, z), 1, yaw).visibility_range_end = 48
