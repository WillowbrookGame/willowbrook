extends RefCounted
## Decorative pier art, mounted over the fixed ramp, rail and fishing geometry.
const ASSET := preload("res://game/beach_art/finn_fishing_pier/finn-fishing-pier.glb")
const RAMPS := preload("res://game/beach_art/pier_ramp_boards.gd")
const REPLACED := ["NearPierSegment/Dock_Long2","MiddlePierSegment/Dock_Long2","FarPierDeck/Dock_Wide2"]

static func install(scenery: Node3D) -> Node3D:
	var pier := scenery.get_node_or_null("FishingPier") as Node3D
	if pier == null:
		return null
	var active := pier.get_node_or_null("FinnPierArt") as Node3D
	if active != null:
		return active
	var main := pier.get_node_or_null("MainDeckBody/BoxCollision") as CollisionShape3D
	var far := pier.get_node_or_null("FarDeckBody/BoxCollision") as CollisionShape3D
	if main == null or far == null or not main.shape is BoxShape3D or not far.shape is BoxShape3D:
		return null
	if not (main.shape as BoxShape3D).size.is_equal_approx(Vector3(4.4,.4,24.2)) or not (far.shape as BoxShape3D).size.is_equal_approx(Vector3(6.5,.4,12.05)):
		return null
	for path: String in REPLACED:
		if not pier.has_node(path):
			return null
	var art := ASSET.instantiate() as Node3D
	art.name = "FinnPierArt"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.vertex_color_is_srgb = false
	palette.roughness = .94
	palette.cull_mode = BaseMaterial3D.CULL_DISABLED
	for mesh: MeshInstance3D in art.find_children("*","MeshInstance3D",true,false):
		mesh.material_override = palette
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ramp := pier.get_node("Ramp") as MeshInstance3D
	art.add_child(RAMPS.make([ramp],palette))
	var label := Label3D.new()
	label.text = "FINN’S FISHING PIER"
	label.position = Vector3(-3.78,1.922,1.934)
	label.font_size = 48
	label.pixel_size = .0037
	label.modulate = Color("fff1ce")
	label.outline_size = 0
	label.double_sided = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.add_child(label)
	pier.add_child(art)
	for path: String in REPLACED:
		(pier.get_node(path) as Node3D).hide()
	return art
