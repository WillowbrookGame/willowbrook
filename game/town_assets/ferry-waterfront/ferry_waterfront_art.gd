extends RefCounted
## Town-only art. The collision footprint and live ferry are owned by Town.
const ART := preload("res://game/town_assets/ferry-waterfront/ferry-waterfront.glb")
const PAVERS := preload("res://game/town_assets/ferry-waterfront/ferry-limestone.png")
const KEEP_PIER := ["MeshInstance3D38", "MeshInstance3D39", "Label3D40", "Label3D41"]

static func install(scenery: Node3D) -> Node3D:
	var waterfront := scenery.get_node_or_null("Waterfront") as Node3D
	if waterfront == null:
		return null
	var pier := waterfront.get_node_or_null("FerryPier") as Node3D
	if pier == null:
		return null
	var existing := pier.get_node_or_null("WaterfrontArt") as Node3D
	if existing != null:
		return existing
	for path in ["MeshInstance3D1", "MeshInstance3D2", "MeshInstance3D3"]:
		if not waterfront.has_node(path):
			push_error("Ferry waterfront art skipped: unexpected original approach")
			return null
	var kit := ART.instantiate() as Node3D
	kit.name = "WaterfrontArt"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .94
	var stone := StandardMaterial3D.new()
	stone.albedo_texture = PAVERS
	stone.roughness = 1.0
	stone.texture_repeat = true
	stone.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for surface: MeshInstance3D in kit.find_children("*", "MeshInstance3D", true, false):
		if surface.name == "FerryPavers":
			surface.material_override = stone
		else:
			surface.material_override = palette
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for path in ["MeshInstance3D1", "MeshInstance3D2", "MeshInstance3D3"]:
		# Hiding the old mesh does not disable its deck collider descendant.
		(waterfront.get_node(path) as Node3D).hide()
	for old in pier.get_children():
		if old is MeshInstance3D and old.name not in KEEP_PIER:
			old.hide()
	pier.add_child(kit)
	var water := waterfront.get_node_or_null("TownBayWater") as MeshInstance3D
	if OS.has_feature("web") and water != null:
		_install_web_bay(water)
	return kit


static func _install_web_bay(water: MeshInstance3D) -> void:
	# Depth and shore color stay anchored. Scroll a small seamless tile over them.
	water.mesh = load("res://game/town_assets/ferry-waterfront/town_bay.res")
	var material := water.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
	water.material_override = material
	# Whole tile counts close the loop at the original crest speed.
	water.create_tween().set_loops().tween_property(
			material, "uv1_offset", Vector3(-4, -3, 0), 112.0).from(Vector3.ZERO)
