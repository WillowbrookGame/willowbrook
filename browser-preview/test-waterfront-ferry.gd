extends "res://game/test_island_ferry.gd"
const CHECK_ART := preload("res://game/town_assets/ferry-waterfront/ferry_waterfront_art.gd")

func _initialize() -> void:
	node_added.connect(_art_on_town)
	super._initialize()

func _art_on_town(node: Node) -> void:
	if node.scene_file_path == "res://game/town.tscn":
		_mount_art.call_deferred(node)

func _mount_art(town: Node) -> void:
	if is_instance_valid(town):
		_check(CHECK_ART.install(town.get_node("TownLayout/TownScenery")) != null, "Waterfront art could not be installed during the real trip")
