extends RefCounted
## Keep Marina, the stand's authored solid body, and fish sale interaction in place.
const ASSET := preload("res://game/beach_art/marina_snacks/marina-snacks.glb")

static func install(scenery: Node3D) -> Node3D:
	var lot := scenery.get_node_or_null("Shops/SnackKiosk") as Node3D
	if lot == null:
		return null
	var active := lot.get_node_or_null("MarinaSnacks") as Node3D
	if active != null:
		return active
	var old := lot.get_node_or_null("Model") as Node3D
	var shell := lot.get_node_or_null("SolidBody/BoxCollision") as CollisionShape3D
	if old == null or shell == null or not shell.shape is BoxShape3D:
		return null
	if not (shell.shape as BoxShape3D).size.is_equal_approx(Vector3(9.8,4.8,6.8)):
		return null
	var art := ASSET.instantiate() as Node3D
	art.name = "MarinaSnacks"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = false
	palette.roughness = .92
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = palette
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for row: Array in [
		["MARINA'S SNACK SHOP", Vector3(0,4.24,-.203), 78, .0070],
		["CATCH BUYBACK", Vector3(3.43,.66,.080), 43, .0041],
		["SNACKS", Vector3(-3.43,.66,.080), 43, .0045],
		["TODAY AT THE BEACH\n\nSNACKS   •   COLD DRINKS\n\nWE BUY FISH", Vector3(-2.60,2.20,6.565), 42, .0048],
	]:
		var letter := Label3D.new()
		letter.text = row[0]
		letter.position = row[1]
		letter.rotation.y = PI
		letter.font_size = row[2]
		letter.pixel_size = row[3]
		letter.modulate = Color("fff1ce")
		letter.outline_size = 0
		letter.double_sided = false
		letter.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		art.add_child(letter)
	lot.add_child(art)
	old.hide()
	return art
