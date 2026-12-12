extends RefCounted
## Replace only the dock's visible shell. The existing ramps, decks, and guards stay solid.
const ASSET := preload("res://game/beach_art/deep_sea_charters/deep-sea-charters.glb")

const RAMPS := preload("res://game/beach_art/pier_ramp_boards.gd")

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
	art.add_child(RAMPS.make([lot.get_node("MainRamp") as MeshInstance3D, lot.get_node("SideRamp") as MeshInstance3D],palette))
	lot.add_child(art)
	old.hide()
	return art
