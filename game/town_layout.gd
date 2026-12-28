extends Node3D
## Town's fixed map is authored in town_scenery.tscn. This script only binds
## the parts that change at runtime and retains the existing route contract.
const ROOFS := preload("res://game/inventory/roof_surfaces.gd")
const ROOT := "res://game/town_assets/"
const ROUTES = preload("res://game/town_routes.gd")
const WORLD_BOUNDS := ROUTES.WORLD_BOUNDS
const SPAWN := ROUTES.SPAWN
const ARENA_DOOR := ROUTES.ARENA_DOOR
const ARCADE_DOOR := ROUTES.ARCADE_DOOR
# Exact browser interaction points, separate from art and collision tolerances.
const HALL_ROUTE := preload("res://game/network/browser/city_hall_route.json")
const HALL_ART := preload("res://game/city_hall/exterior.gd")
const CITY_HALL_DOOR := Vector3(27.6,0,-44.2)
const BUSINESS_DOORS := {
	"bank": Vector3(-56.142857,0,-45), "vet": Vector3(-20.142857,0,-45),
	"salon": Vector3(15.857143,0,-45), "store": Vector3(-16,0,20.5),
	"cafe": Vector3(16,0,20.5), "library": Vector3(-16,0,-19),
	"arcade": ARCADE_DOOR, "city_hall": CITY_HALL_DOOR,
}
const BUSINESS_RETURN_OFFSETS := {
	"bank": Vector3(0,0.04,2.2), "vet": Vector3(0,0.04,2.2), "salon": Vector3(0,0.04,2.2),
	"store": Vector3(0,0.04,-2.2), "cafe": Vector3(0,0.04,-2.2),
	"library": Vector3(0,0.04,2.2), "arcade": Vector3(0,0.04,2.2), "city_hall": Vector3(0,0.04,2.0),
}
const HOME_DOORS := [
	Vector3(-51,0,-19),Vector3(-51,0,5),Vector3(-51,0,29),
	Vector3(51,0,-19),Vector3(51,0,5),Vector3(51,0,29),
]
const PLAYGROUND_ENTRIES := {
	"swing-0": Vector3(51,0,49.8), "slide": Vector3(43.15,0,45.1),
	"seesaw-0": Vector3(42.5,0,53.55), "seesaw-1": Vector3(42.5,0,56.45),
}
const OUTDOOR_ROLES := {
	"nursery": Vector3(-23,0,46.6),
	"singing": Vector3(49,0,-47.5), "job_board": Vector3(10,0,4),
	"car_lot": ROUTES.WILLOW_WHEELS, "scooter_bay": Vector3(-20,0,5),
}
const BEACH_DOOR := ROUTES.BEACH_DOOR
const BEACH_RETURN := ROUTES.BEACH_RETURN
const SCENERY := preload("res://game/town_scenery.tscn")
const FERRY := preload("res://game/ferry_landing.gd")
const FERRY_SHORE := preload("res://game/ferry_shore.gd")
const POND := preload("res://game/pond/pond.gd")
const STAGE_GEOM := preload("res://game/starlight/stage_geometry.gd")
const NPC_SCRIPT := preload("res://game/town_npcs.gd")
const HOME_ART := "res://game/home/exterior_art/"
const HOUSE_PAINT := preload("res://game/home/house_paint.gd")
const TOWN_ROAD_ART := preload("res://game/town_assets/town-road-art/town_road_art.gd")
const FERRY_WATERFRONT_ART := preload("res://game/town_assets/ferry-waterfront/ferry_waterfront_art.gd")
const TOWN_SKATE_GATE_ART := preload("res://game/skatepark/gate_art/town_skate_gate_art.gd")
const WILLOW_WHEELS_ART := preload("res://game/vehicles/lot_art/willow_wheels_art.gd")
const SCOOTER_STATION_ART := preload("res://game/vehicles/scooter_art/scooter_station_art.gd")
const CURB_GRINDS := preload("res://game/skatepark/town_curb_grinds.gd")
const SIDE_DRIVEWAYS := preload("res://game/vehicles/side_driveways.gd")
const DRIVEWAY_ROWS := [-24.0,0.0,24.0]

const HOME_FACADES := {
	"starter": [HOME_ART + "house-starter.glb", Vector3(7,6,7), 0.0],
	"cottage": [HOME_ART + "house-cottage.glb", Vector3(9,7,8), 0.0],
	"family": [HOME_ART + "house-family.glb", Vector3(11,8,10), 0.0],
}
var _facades: Dictionary = {}

@onready var scenery: Node3D = get_node_or_null("TownScenery")
var _starter_facades: Array[Node3D] = []


var _roof_shapes: Dictionary = {}
const BAKED_ROOFS := "res://game/inventory/town_roofs.res"

func _ready() -> void:
	if not get_tree().has_meta("build_town_roofs") and ResourceLoader.exists(BAKED_ROOFS):
		var roofs := load(BAKED_ROOFS)
		if roofs != null: _roof_shapes = roofs.get_meta("shapes",{})
	# SceneTree tests can still construct TownLayout directly.
	if scenery == null:
		scenery = SCENERY.instantiate()
		add_child(scenery)
	# The west curb is now a through junction. Set the whole trees back
	# before streaming so the art and solid trunks stay together.
	if "--cedar-grove" in OS.get_cmdline_user_args():
		for id in [23,24,25]:
			scenery.get_node("Trees/Tree_%d" % id).position.x = -82.
	var walk_library := "--library-stream" in OS.get_cmdline_user_args()
	if walk_library:
		var model := "res://game/library/exterior_art/walk-in-library.glb"
		if ResourceLoader.exists(model):
			scenery.get_node("ShopsAndLots/WillowLibrary/Art/WillowLibraryOriginal").model_path = model
			scenery.get_node("Trees/Tree_43").position = Vector3(-27.6,0,-26)
			_roof_shapes = _roof_shapes.duplicate()
			_roof_shapes.erase("WillowLibrary")
			set_meta("walk_library",true)
	preload("res://game/town_stream.gd").install(self, scenery, not _roof_shapes.is_empty())
	if has_node("TownStream"):
		$TownStream.link_trim(scenery.get_node("NurseryAndGarden/CommunityGarden"))
	_apply_scenery_finish()
	# Keep the old roadside tree but clear the new west wall and approach.
	var civic_tree := scenery.get_node("Trees/Tree_16") as Node3D
	civic_tree.position = Vector3(27.6,0,-55.4)
	HALL_ART.install(self)
	POND.install(scenery.get_node("Pond"))
	STAGE_GEOM.install(scenery.get_node("StarlightStageGrounds"))
	var curb_gaps: Array[Rect2] = [Rect2(-23, 4.0, 6, 4.2)]
	for side in [-1, 1]:
		for row: float in DRIVEWAY_ROWS:
			curb_gaps.append(driveway_rect(side, row))
	var roads := scenery.get_node("Roads") as Node3D
	CURB_GRINDS.install(roads, curb_gaps)
	TOWN_ROAD_ART.install(roads)
	FERRY_WATERFRONT_ART.install(scenery)
	var ground := scenery.get_node("Ground") as MeshInstance3D
	FERRY_SHORE.install(ground,ground.get_node("SolidBody/CollisionShape3D1"),FERRY_SHORE.TOWN_BERTH)
	TOWN_SKATE_GATE_ART.install(scenery)
	WILLOW_WHEELS_ART.install(scenery)
	SCOOTER_STATION_ART.install(scenery)
	for shop: Node3D in scenery.get_node("ShopsAndLots").get_children():
		var art := shop.get_node_or_null("Art") as Node3D
		if art != null: _static_roof(shop,art)
	var warehouse := scenery.get_node("PaintballExterior/PaintballWarehouseExterior") as Node3D
	if walk_library and has_node("TownStream"):
		# Keep the original shell for the roof bake and the live entrance hinge.
		var slot := scenery.get_node("ShopsAndLots/WillowLibrary/Art/WillowLibraryOriginal")
		if slot.get_child_count(): $TownStream.link_trim(slot.get_child(0))
	_static_roof(warehouse,warehouse)
	var arcade := scenery.get_node("ArcadeExterior") as Node3D
	_static_roof(arcade,arcade.get_node("WillowArcade"),.10)
	var stage := scenery.get_node("StarlightStageGrounds/StarlightStage") as Node3D
	_static_roof(stage,stage.get_node("ExteriorArt"))
	for plot in HOME_DOORS.size():
		var starter := scenery.get_node("StarterHomes/HouseExterior_%d" % (plot+1)) as Node3D
		_static_roof(starter,starter.get_child(0) as Node3D)
		_starter_facades.append(starter)
		if has_node("TownStream"):
			$TownStream.link_trim(starter.get_child(0))
		_facades[plot] = starter
	var ferry := FERRY.new()
	ferry.name = "FerryLanding"
	add_child(ferry)
	ferry.position = BEACH_DOOR + Vector3(0,.065,0)
	ferry.build("Island")
	var town_npcs := NPC_SCRIPT.new()
	town_npcs.name = "TownNpcs"
	add_child(town_npcs)


# Static geometry is baked in parent coordinates, including each starter's
# offset. Upgraded homes retain the dynamic path below.
func _static_roof(parent: Node3D, art: Node3D, min_height := 1.4) -> void:
	var shape := _roof_shapes.get(String(parent.name)) as ConcavePolygonShape3D
	if shape != null:
		ROOFS.attach(parent,shape)
		return
	ROOFS.add(parent,art,min_height)

func _apply_scenery_finish() -> void:
	# Use Godot's bundled fallback font, not an embedded copy or an OS font.
	for label: Label3D in scenery.find_children("*","Label3D",true,false):
		if label.font is FontVariation:
			label.font.base_font = ThemeDB.fallback_font
	# Inherited meshes stay owned by the original assets. Reapply the
	# original low-cost foliage settings without embedding imported meshes.
	for area in ["Pond","NurseryAndGarden"]:
		for item: Node3D in scenery.get_node(area).find_children("*","Node3D",true,false):
			var file := item.scene_file_path.get_file()
			if file.begins_with("flower_") or file.begins_with("crops_") or file.begins_with("plant_bushSmall") or file.begins_with("lily_"):
				if item is GeometryInstance3D:
					item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				for mesh: GeometryInstance3D in item.find_children("*","GeometryInstance3D",true,false):
					mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func driveway_rect(side: int,row: float) -> Rect2:
	return SIDE_DRIVEWAYS.rect(side,row)


static func on_driveway(at: Vector3) -> bool:
	var point := Vector2(at.x,at.z)
	for side: int in [-1,1]:
		for row: float in DRIVEWAY_ROWS:
			if driveway_rect(side,row).has_point(point):
				return true
	return false


func home_facade(plot: int) -> Node3D:
	return _facades[plot]


## Cosmetic tier comes from the server for all Town viewers, or the offline own plot.
## The road-side portal anchor never moves: upgrades grow into the lot, not the road.
func set_home_exteriors(rows: Array) -> void:
	var requested: Dictionary = {}
	for row in rows:
		if row is Dictionary:
			var plot := int(row.get("plot",-1))
			var variant := str(row.get("variant",""))
			if plot >= 0 and plot < HOME_DOORS.size() and HOME_FACADES.has(variant):
				requested[plot] = {"variant": variant, "paint": str(row.get("paint", "default"))}
	for plot in range(HOME_DOORS.size()):
		var appearance: Dictionary = requested.get(plot, {})
		_set_home_facade(plot, str(appearance.get("variant", "starter")), str(appearance.get("paint", "default")))

func _set_home_facade(plot: int, variant: String, paint: String) -> void:
	var old := _facades.get(plot) as Node3D
	if is_instance_valid(old) and old.get_meta("variant") == variant:
		HOUSE_PAINT.apply_to(old, paint)
		return
	var starter := _starter_facades[plot]
	if old == starter:
		starter.hide()
		starter.process_mode = Node.PROCESS_MODE_DISABLED
	elif is_instance_valid(old):
		if has_node("TownStream"): $TownStream.unlink_trim(old.get_child(0))
		remove_child(old)
		old.queue_free()
	if variant == "starter":
		starter.process_mode = Node.PROCESS_MODE_INHERIT
		starter.show()
		_facades[plot] = starter
		HOUSE_PAINT.apply_to(starter, paint)
		return
	var info: Array = HOME_FACADES[variant]
	var desired: Vector3 = info[1]
	var model := (load(info[0]) as PackedScene).instantiate() as Node3D
	add_child(model)
	var raw := _measure(model)
	var orientation := Basis(Vector3.UP,float(info[2]))
	var footprint := Transform3D(orientation,Vector3.ZERO) * raw
	var scale_factor := desired / footprint.size
	var anchor: Vector3 = HOME_DOORS[plot]
	# The eaves end just behind the interaction, while a solid wall face starts
	# farther back. Keep the middle of the front approach free at all tiers.
	var front := anchor.z-0.35
	var shifted := Vector3(anchor.x,0,front-desired.z*0.5)
	var centered := Vector3(footprint.get_center().x,footprint.position.y,footprint.get_center().z)
	var shell := Node3D.new()
	shell.name = "HouseExterior_%d" % (plot+1)
	shell.set_meta("variant",variant)
	add_child(shell)
	model.reparent(shell,false)
	model.transform = Transform3D(orientation.scaled(scale_factor),shifted-centered*scale_factor)
	var solid := StaticBody3D.new()
	solid.name = "HouseWalls"
	shell.add_child(solid)
	solid.position = Vector3(anchor.x,1.6,shifted.z-0.27)
	var shape_node := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	# Exclude eaves and steps, but follow the tier footprint instead of keeping
	# a starter-sized invisible blocker inside a larger facade.
	shape.size = Vector3(desired.x*0.88,3.2,desired.z-1.0)
	shape_node.shape = shape
	solid.add_child(shape_node)
	ROOFS.add(shell,model)
	if has_node("TownStream"): $TownStream.link_trim(model)
	_facades[plot] = shell
	HOUSE_PAINT.apply_to(shell, paint)

func _measure(model: Node3D) -> AABB:
	# Include actual imported root transforms and every mesh descendant.
	var to_local := global_transform.affine_inverse()
	var bounds := AABB()
	var first := true
	var meshes := model.find_children("*","MeshInstance3D",true,false)
	if model is MeshInstance3D:
		meshes.push_back(model)
	for mi: MeshInstance3D in meshes:
		var box := to_local * mi.global_transform * mi.get_aabb()
		bounds = box if first else bounds.merge(box)
		first = false
	return bounds
