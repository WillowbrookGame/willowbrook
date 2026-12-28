extends RefCounted
## Visual replacement only. The authored portal and solid box stay in the Beach scene.
const ASSET := preload("res://game/beach_art/island_dive_shop/island-dive-co.glb")
const ROOT := "IslandDiveCo"

static func install(scenery: Node3D, exterior: PackedScene = ASSET) -> Node3D:
	var lot := scenery.get_node_or_null("Shops/DiveShop") as Node3D
	if lot == null:
		return null
	var active := lot.get_node_or_null(ROOT) as Node3D
	if active != null:
		return active
	var stock := lot.get_node_or_null("dive-shop") as Node3D
	var collider := lot.get_node_or_null("SolidBody/BoxCollision") as CollisionShape3D
	if stock == null or collider == null or not collider.shape is BoxShape3D:
		return null
	if not (collider.shape as BoxShape3D).size.is_equal_approx(Vector3(8.8,5.3,7.0)):
		return null
	var art := exterior.instantiate() as Node3D
	art.name = ROOT
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = false
	palette.roughness = .90
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = palette
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row: Array in [
		["ISLAND DIVE CO.", Vector3(.39,4.18,3.758), 94, .0069],
		["REEF TRIPS", Vector3(.85,.48,3.754), 36, .0033],
	]:
		var letter := Label3D.new()
		letter.text = row[0]
		letter.position = row[1]
		letter.font_size = row[2]
		letter.pixel_size = row[3]
		letter.modulate = Color("fff5dc")
		letter.outline_size = 0
		letter.double_sided = false
		letter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.add_child(letter)
	lot.add_child(art)
	stock.hide()
	return art
