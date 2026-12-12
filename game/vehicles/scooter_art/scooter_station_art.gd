extends RefCounted
## Town scooter station art. Do not move the pad, rack collision, rails, or scooter poses.
const ASSET := preload("res://game/vehicles/scooter_art/scooter-station.glb")
const ROOT := "ScooterStationArt"
const ORIGINALS := [
	"ScooterRack/Art", "Sign_ScooterParking", "MeshInstance3D3",
	"MeshInstance3D4", "MeshInstance3D5",
]

static func install(scenery: Node3D) -> Node3D:
	var bays := scenery.get_node_or_null("VehicleBays") as Node3D
	if bays == null:
		return null
	var installed := bays.get_node_or_null(ROOT) as Node3D
	if installed != null:
		return installed
	var old: Array[Node3D] = []
	for path: String in ORIGINALS:
		var node := bays.get_node_or_null(path) as Node3D
		if node == null:
			return null
		old.append(node)
	var art := ASSET.instantiate() as Node3D
	art.name = ROOT
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = .86
	for mesh: MeshInstance3D in art.find_children("*", "MeshInstance3D", true, false):
		mesh.material_override = material
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bays.add_child(art)
	art.position.x = -20
	for node in old:
		node.hide()
	return art
