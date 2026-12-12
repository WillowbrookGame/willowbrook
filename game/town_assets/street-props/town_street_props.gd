extends RefCounted
## One visual-only, statically batched Town kit. Preserve layout anchors and physics.
const FURNITURE := preload("res://game/town_assets/street-props/cafe-bank-street-props.glb")
const ROOT_NAME := "TownStreetFurniture"
const REPLACED := [
	"StreetLandmarks/StreetSignPost", "StreetLandmarks/StreetSignPost2",
	"StreetLandmarks/StreetPostCap", "StreetLandmarks/StreetPostCap2",
	"VillageGreen/StreetLantern9", "VillageGreen/StreetLantern10",
]

static func install(scenery: Node3D) -> bool:
	if scenery.has_node(ROOT_NAME):
		return true
	var originals: Array[Node3D] = []
	for path: String in REPLACED:
		var node := scenery.get_node_or_null(path) as Node3D
		if node == null:
			# Keep the previous art if the authored scene changes.
			push_warning("Town street props not installed; missing " + path)
			return false
		originals.append(node)

	var art := FURNITURE.instantiate() as Node3D
	if art == null:
		return false
	art.name = ROOT_NAME
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .88
	for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = palette
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scenery.add_child(art)
	for node in originals:
		node.hide()
	return true
