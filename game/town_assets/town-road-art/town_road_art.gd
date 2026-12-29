extends RefCounted
## Render-only replacement. The authored Road_* nodes still own collision
## and the original transforms used to build Town's curb grind rails.
const BANK := preload("res://game/town_assets/bank-block-street/bank-block-street.glb")
const CHUNKS := preload("res://game/town_assets/town-road-art/town-road-art.glb")
const SWAPPED_TILE := "Road_-6_-1"
const ROAD_LIST := "res://game/town_assets/town-road-art/road_tiles.json"

static func install(roads: Node3D) -> void:
	var originals: Array[Node3D] = []
	var names: Array[String] = []
	for child in roads.get_children():
		if child is Node3D and child.name.begins_with("Road_"):
			var coordinates := str(child.name).split("_")
			if coordinates.size() != 3 or not coordinates[1].is_valid_int() or not coordinates[2].is_valid_int():
				return
			var expected := Vector3(coordinates[1].to_int() * 12, 0.015, coordinates[2].to_int() * 12)
			if not child.position.is_equal_approx(expected):
				push_warning("Town road art needs regeneration; using original roads.")
				return
			originals.append(child)
			names.append(str(child.name))
	names.sort()
	var manifest: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROAD_LIST))
	if not manifest is Dictionary or names != manifest.get("tiles", []):
		push_warning("Town road art does not match the authored grid; using original roads.")
		return

	var art := Node3D.new()
	art.name = "TownRoadArt"
	var estate := CHUNKS.instantiate() as Node3D
	var bank := BANK.instantiate() as Node3D
	apply_palette(estate)
	estate.name = "RoadChunks"
	art.add_child(estate)
	art.add_child(bank)
	bank.position = Vector3(-48, 0, -36)
	for mesh: MeshInstance3D in bank.find_children("*", "MeshInstance3D", true, false):
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roads.add_child(art)
	for tile in originals:
		tile.hide()
## The main Town entrance can replace one regular tile with Neighborhood Lane.
static func set_neighborhood_lane_visible(roads: Node3D, lane_visible: bool) -> void:
	var replacement := roads.get_node_or_null("TownRoadArt/RoadChunks/NeighborhoodRoadTile") as Node3D
	var original := roads.get_node_or_null(SWAPPED_TILE) as Node3D
	if replacement != null:
		replacement.visible = not lane_visible
	if original != null:
		original.visible = replacement == null and not lane_visible


static func apply_palette(estate: Node3D) -> void:
	var palette := StandardMaterial3D.new()
	palette.vertex_color_use_as_albedo = true
	palette.roughness = 0.94
	for batch: MeshInstance3D in estate.find_children("*", "MeshInstance3D", true, false):
		batch.material_override = palette
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
