extends Node3D
## A single mountain mesh on foot, shared beach surfaces while at sea.
const Paint := preload("res://game/snowbell/shapes.gd")
const BACKDROPS := [&"North",&"South",&"East",&"West"]
var queue: Array[Node] = []
var finished := false

static func skyline(coast: Node3D) -> MeshInstance3D:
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
	paint.quad(Vector3(-1900,-5.4,-1900),Vector3(1900,-5.4,-1900),
		Vector3(1900,-5.4,1900),Vector3(-1900,-5.4,1900),Color("71b7cb"))
	var peaks := paint.put(coast,"Snowbell")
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
			art.mesh = node.mesh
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
