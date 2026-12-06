extends "res://game/test_island_ferry.gd"
const CHECK_ART := preload("res://game/town_assets/ferry-waterfront/ferry_waterfront_art.gd")

func _initialize() -> void:
	scene_changed.connect(_mount_art)
	super._initialize()

func _mount_art() -> void:
	if current_scene != null and current_scene.scene_file_path == "res://game/town.tscn":
		_check(CHECK_ART.install(current_scene.get_node("TownLayout/TownScenery")) != null, "Waterfront art could not be installed during the real trip")
