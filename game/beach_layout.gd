extends "res://game/beach_runtime.gd"
## Willowbrook Island preserves the original beach activity coordinates.
const ROOFS := preload("res://game/inventory/roof_surfaces.gd")
const FERRY = preload("res://game/ferry_landing.gd")
const FERRY_SHORE := preload("res://game/ferry_shore.gd")
const ISLAND_PROMENADE := preload("res://game/beach_art/island_promenade/island_promenade.gd")
const ISLAND_DIVE_ART := preload("res://game/beach_art/island_dive_shop/island_dive_art.gd")
const MARINA_SNACKS_ART := preload("res://game/beach_art/marina_snacks/marina_snacks_art.gd")
const DEEP_SEA_CHARTER_ART := preload("res://game/beach_art/deep_sea_charters/deep_sea_charter_art.gd")
const FINN_PIER_ART := preload("res://game/beach_art/finn_fishing_pier/finn_fishing_pier_art.gd")
const FINN_ROD_DISPLAY := preload("res://game/beach_art/pier_spinning_rod/finn_rod_display.gd")
const BASE := preload("res://game/beach_base.tscn")
const SCENERY := preload("res://game/beach_scenery.tscn")

func _ready() -> void:
	if departure_only:
		add_child(BASE.instantiate())
		return
	var scenery := SCENERY.instantiate() as Node3D
	add_child(scenery)
	ISLAND_PROMENADE.install(scenery)
	var sand := scenery.get_node("BeachBase/Sand") as MeshInstance3D
	FERRY_SHORE.install(sand,sand.get_node("SandBody/BoxCollision"),FERRY_SHORE.ISLAND_BERTH)
	ISLAND_DIVE_ART.install(scenery)
	MARINA_SNACKS_ART.install(scenery)
	DEEP_SEA_CHARTER_ART.install(scenery)
	FINN_PIER_ART.install(scenery)
	# Beyond this range the small lettering resolves to flecks on a tablet.
	for sign: Label3D in scenery.find_children("*","Label3D",true,false):
		sign.visibility_range_end = 42.0 if sign.font_size >= 72 else 32.0
		sign.visibility_range_end_margin = 2.0
	for path: String in ["Shops/DiveShop","Shops/SnackKiosk","Shops/BeachSlide"]:
		var shop := scenery.get_node(path) as Node3D
		ROOFS.add(shop,shop.get_child(0) as Node3D)
	var marina := scenery.get_node("Shops/Marina") as Node3D
	ROOFS.add(marina, marina, .1)
	var ferry := FERRY.new()
	ferry.name = "FerryLanding"
	add_child(ferry)
	var pier := scenery.get_node("FerryPier") as Node3D
	ferry.global_transform = pier.global_transform
	ferry.build("Town")
	# Update bobbing hulls before the player samples moving-platform contact.
	process_physics_priority = -20
	for boat: Node3D in scenery.get_node("MooredBoats").get_children():
		_add_boat_hull(boat as AnimatableBody3D)
		_boats.append(boat)
		_boat_anchors.append(Vector2(boat.position.y,boat.rotation.z))
	_play_animation(scenery.get_node("Shops/Marina"),"idle")
	var fisher := scenery.get_node("FishingPier/FinnDisplay") as Node3D
	_play_animation(fisher.get_node("Finn"),"holding-right")
	var rod_display := FINN_ROD_DISPLAY.new()
	rod_display.name = "RodDisplay"
	fisher.add_child(rod_display)
	rod_display.bind(fisher)
