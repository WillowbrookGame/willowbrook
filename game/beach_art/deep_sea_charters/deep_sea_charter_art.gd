extends RefCounted
## Replace only the dock's visible shell. The existing ramps, decks, and guards stay solid.
const ASSET := preload("res://game/beach_art/deep_sea_charters/deep-sea-charters.glb")

static func install(scenery: Node3D) -> Node3D:
	var lot := scenery.get_node_or_null("CharterDock") as Node3D
	if lot == null:
		return null
	var active := lot.get_node_or_null("DeepSeaCharters") as Node3D
	if active != null:
		return active
	var old := lot.get_node_or_null("Model") as Node3D
	var deck := lot.get_node_or_null("MainDockBody/BoxCollision") as CollisionShape3D
	if old == null or deck == null or not deck.shape is BoxShape3D:
		return null
	if not (deck.shape as BoxShape3D).size.is_equal_approx(Vector3(4,.43,20)):
		return null
	var art := ASSET.instantiate() as Node3D
	art.name = "DeepSeaCharters"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = false
	palette.roughness = .94
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = palette
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row: Array in [
		["DEEP SEA CHARTERS",Vector3(-7.5,4.69,7.434),74,.0055],
		["TRIPS COMING SOON",Vector3(-6.33,2.57,7.422),44,.0027],
	]:
		var label := Label3D.new()
		label.text = row[0]
		label.position = row[1]
		label.font_size = row[2]
		label.pixel_size = row[3]
		label.modulate = Color("fff1ce")
		label.outline_size = 0
		label.double_sided = false
		label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.add_child(label)
	# Anchor the board surfaces to the real ramp transforms, including their slope.
	var strips := SurfaceTool.new()
	strips.begin(Mesh.PRIMITIVE_TRIANGLES)
	strips.set_material(palette)
	var shades := [Color("a47b5a").srgb_to_linear(), Color("b99470").srgb_to_linear(), Color("ac8765").srgb_to_linear()]
	for name: String in ["MainRamp","SideRamp"]:
		var ramp := lot.get_node(name) as MeshInstance3D
		var box := ramp.mesh as BoxMesh
		var step := box.size.z/7.0
		var y := box.size.y*.5 + .012
		for i in 7:
			var z0 := -box.size.z*.5 + step*i + .008
			var z1 := z0 + step - .016
			var x := box.size.x*.5 - .015
			var v := [Vector3(-x,y,z0),Vector3(x,y,z0),Vector3(x,y,z1),Vector3(-x,y,z1)]
			for k: int in [0,1,2,0,2,3]:
				strips.set_color(shades[(i*5 + (1 if name == "SideRamp" else 0)) % shades.size()])
				strips.set_normal(ramp.basis.y.normalized())
				strips.add_vertex(ramp.transform * v[k])
	var ramp_boards := MeshInstance3D.new()
	ramp_boards.name = "RampBoards"
	ramp_boards.mesh = strips.commit()
	ramp_boards.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.add_child(ramp_boards)

	lot.add_child(art)
	old.hide()
	return art
