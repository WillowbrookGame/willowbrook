extends RefCounted
## Replace art only; the display anchors, shop and all original bodies stay put.
const LOT_ART := preload("res://game/vehicles/lot_art/willow-wheels-lot.glb")
const LOT_PATH := "VehicleBays/WillowWheels"
const REPLACED := [
	"Apron", "SalesWalkupStripe",
	"HatchbackPad", "ConvertiblePad", "SportyPad",
	"HatchbackStop", "ConvertibleStop", "SportyStop", "SalesDesk/Art",
	"MeshInstance3D17", "MeshInstance3D18", "MeshInstance3D19",
	"Sign_WillowWheels/SignArt",
]

static func install(scenery: Node3D) -> Node3D:
	var lot := scenery.get_node_or_null(LOT_PATH) as Node3D
	if lot == null:
		return null
	var existing := lot.get_node_or_null("MotorCourtArt") as Node3D
	if existing != null:
		return existing
	for path: String in REPLACED:
		if not lot.has_node(path):
			push_error("Willow Wheels art skipped: missing original %s" % path)
			return null
	var art := LOT_ART.instantiate() as Node3D
	art.name = "MotorCourtArt"
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = .89
	for part: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		part.material_override = palette
		if part.name == "MotorCourtPaintedApron":
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for path: String in REPLACED:
		(lot.get_node(path) as Node3D).hide()
	lot.add_child(art)
	return art
