extends RefCounted
## Decorative island promenade. Scenery, ferries, activities and terrain still own all physics.
const ASSET := preload("res://game/beach_art/island_promenade/island-promenade.glb")
const LABELS := [
	["Willowbrook Island", Vector3(0,3.33,32.45), 108, .0050],
	["FERRY LANDING", Vector3(0,2.99,32.45), 54, .0044],
	["‹  DIVE SHOP", Vector3(-4.95,1.91,23.64), 46, .0040],
	["‹  BEACH SLIDE", Vector3(-4.95,1.35,23.64), 43, .0038],
	["BOAT RENTALS  ›", Vector3(5,1.91,23.64), 44, .0039],
	["FISHING PIER  ↑", Vector3(5,1.35,23.64), 43, .0039],
	["FISHING PIER", Vector3(4.29,1.91,8.39), 45, .0040],
	["Rods this way  ‹", Vector3(4.29,1.35,8.39), 41, .0037],
	["BEACH SLIDE", Vector3(-42,1.91,16.49), 46, .0040],
	["Ladder  ‹", Vector3(-42,1.35,16.49), 43, .0038],
	["BOAT RENTALS", Vector3(35.62,1.91,10.99), 45, .0040],
	["Dock  ‹", Vector3(35.62,1.35,10.99), 44, .0038],
]

static func install(scenery: Node3D) -> Node3D:
	var active := scenery.get_node_or_null("IslandPromenade") as Node3D
	if active != null:
		return active
	var old_path := scenery.get_node_or_null("PathToFerry") as MeshInstance3D
	if old_path == null or not scenery.has_node("FerryPier/LandingDeckBody"):
		return null
	var art := ASSET.instantiate() as Node3D
	art.name = "IslandPromenade"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = false
	palette.roughness = .94
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for surface: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		surface.material_override = palette
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row: Array in LABELS:
		var sign := Label3D.new()
		sign.text = row[0]
		sign.position = row[1]
		sign.font_size = row[2]
		sign.pixel_size = row[3]
		sign.modulate = Color("fff4ce")
		sign.outline_size = 0
		sign.double_sided = false
		sign.no_depth_test = false
		sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.add_child(sign)
	scenery.add_child(art)
	old_path.hide()
	return art
