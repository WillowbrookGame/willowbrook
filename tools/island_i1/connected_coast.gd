extends Node3D
## A single mountain mesh on foot, shared beach surfaces while at sea.
const Paint := preload("res://game/snowbell/shapes.gd")
const BACKDROPS := [&"North",&"South",&"East",&"West"]
var queue: Array[Node] = []
var finished := false

static func skyline(coast: Node3D, split_sea := false) -> MeshInstance3D:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://survey.json"))
	var routes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://connected_routes.json"))
	var chart: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://geography.json"))
	var basin: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://voyage_basin.json"))
	var paint := Paint.new()
	for i in data.peaks.size():
		if float(i) in routes.omit or float(i) in basin.runwayOmissions: continue
		var f: Array = data.peaks[i]
		var p := Vector3(f[0],-6,f[1])
		var radius: float = basin.peakRadii.get(str(i),f[2])
		var h: float = f[3]
		paint.cone(p,h*.69,radius,radius*.56,Color("557ca3"),8)
		paint.cone(p+Vector3.UP*h*.68,h*.32,radius*.59,radius*.12,Color("e3f4ff"),8)
	# The Town water tile ends before the mountains. Continue the sea
	# below the tile so the foot of the ridge meets water at every angle.
	# Separate the old horizon filler only for a shared bay. At its
	# miniature scale it would otherwise draw through a swimmer's torso.
	var filler := Paint.new() if split_sea else paint
	filler.quad(Vector3(-1900,-5.4,-1900),Vector3(1900,-5.4,-1900),
		Vector3(1900,-5.4,1900),Vector3(-1900,-5.4,1900),Color("71b7cb"))
	var peaks := paint.put(coast,"Snowbell")
	if split_sea: filler.put(peaks,"HorizonWater")
	peaks.top_level = true
	peaks.scale = Vector3.ONE*.35
	peaks.rotation.y = -deg_to_rad(chart.snow[2])
	peaks.set_meta("origin",Vector3(chart.snow[0],data.snow_origin[1],chart.snow[1]))
	# The old painted horizon showed an unrelated headland in open water.
	var headland := coast.get_node_or_null("IslandHorizon/GannetPoint")
	if headland: headland.hide()
	# These baked panoramas include rock walls, boats and hills across
	# navigable water. Keep Strand, Pennants and Shade on the actual beach.
	var cove := coast.get_node_or_null("IslandCove/Cove")
	if cove:
		for sector in cove.get_children():
			if sector.name in BACKDROPS: sector.hide()
	return peaks

# The flat Town mesh extends into the swim mask. On the ocean copy,
# sink its outer lip under the chart so only one surface owns the shallows.
# The baked UV.x measures metres inland. Insert a ring at the top of
# the slope to keep the rest of the beach (and its props) at Town height.
# Cache just the visual mesh. Never change the ferry collider or source.
static var _wet_sand: ArrayMesh
const DRY := 1.0
# Bury the seam even at curved corners where the 2 m survey cuts across
# the beach outline. Actual visible underwater slope comes from the bed.
const SKIRT_DEPTH := 1.55

static func sea_sand(source: Mesh) -> ArrayMesh:
	if _wet_sand: return _wet_sand
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var ids: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if ids.is_empty():
		ids.resize(points.size())
		for i in ids.size(): ids[i] = i
	var out := PackedInt32Array()
	var n := points.size()
	for i in range(0,ids.size(),3):
		var a := ids[i]
		var b := ids[i+1]
		var c := ids[i+2]
		# Rotate the odd corner to a, preserving the original winding.
		if (uv[a].x < DRY) == (uv[b].x < DRY):
			if (uv[a].x < DRY) == (uv[c].x < DRY):
				out.append_array(PackedInt32Array([a,b,c]))
				continue
			var last := c
			c = b
			b = a
			a = last
		elif (uv[a].x < DRY) == (uv[c].x < DRY):
			var first := a
			a = b
			b = c
			c = first
		var cut := points.size()
		for k in [b,c]:
			var t := inverse_lerp(uv[a].x,uv[k].x,DRY)
			points.append(points[a].lerp(points[k],t))
			uv.append(Vector2(DRY,lerpf(uv[a].y,uv[k].y,t)))
		out.append_array(PackedInt32Array([a,cut,cut+1,cut,b,c,cut,c,cut+1]))
	for i in n:
		if uv[i].x < DRY:
			points[i].y = minf(points[i].y,SKIRT_DEPTH*(uv[i].x/DRY-1.))
	# The unshaded sand shader only reads position and UV.
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = points
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = out
	_wet_sand = ArrayMesh.new()
	_wet_sand.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return _wet_sand

func begin(link) -> void:
	hide()
	queue.append(link.strip)

func advance() -> void:
	# Copy static draws only. Exclude the ferry, charter hulls, their deck
	# and the horizon because the crossing already owns those models.
	var budget := 96
	while not queue.is_empty() and budget>0:
		var node: Node = queue.pop_back()
		budget -= 1
		if not node is Node3D or not node.visible: continue
		if node.name in BACKDROPS and node.get_parent().name==&"Cove": continue
		if node.name in [&"WillowbrookShuttle",&"IslandBoats",&"IslandCharter",&"IslandHorizon",&"Snowbell",&"FinnDisplay"]: continue
		if node is MeshInstance3D and node.mesh and not node.skin:
			var art := MeshInstance3D.new()
			art.mesh = sea_sand(node.mesh) if node.name == &"Sand" and node.get_parent().name == &"IslandSand" else node.mesh
			art.material_override = node.material_override
			for surface in node.get_surface_override_material_count():
				var material: Material = node.get_surface_override_material(surface)
				if material: art.set_surface_override_material(surface,material)
			art.transform = node.global_transform
			art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(art)
			budget -= 4
		for child in node.get_children(): queue.append(child)
	finished = queue.is_empty()
