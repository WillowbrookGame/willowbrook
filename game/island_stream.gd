extends "res://game/beach_runtime.gd"
## The occupied shore stays solid. The peripheral art follows the walker.
const ROOT := "res://game/ferry_art/"
const ROOFS := preload("res://game/inventory/roof_surfaces.gd")
var town
var dive_shop
var pier: Node3D
var _shapes: Dictionary
var _services: Node3D
var _fishing: Node3D
var _charter: Node3D
var _controls: Array[Node] = []
var _ui_script: Script
var _activity_script: Script
# Keep each loaded dependency alive until the UI script takes ownership.
var _fishing_parts: Array[Resource] = []
var _boats_root: Node3D
var _last_check := Vector3.INF
var _active := false
var arrivals := 0
var departures := 0


func part(key: String) -> Node3D:
	var scene = load(ROOT+"Island"+key+".tscn") as PackedScene
	if scene==null: return null
	var group = scene.instantiate() as Node3D
	add_child(group)
	return group


func prepare(step: int) -> bool:
	match step:
		0:
			_shapes = load(ROOT+"island_shapes.res").get_meta("shapes")
			_services = part("Services")
			if not _services: return false
			for lot in _services.get_node("Shops").get_children():
				ROOFS.attach(lot,_shapes[lot.name])
			_play_animation(_services.get_node("Shops/Marina"),"idle")
		1: load("res://game/beach_art/marina_snacks/marina_snacks_art.gd").install(_services)
		2:
			var exterior := load("res://game/beach_art/island_dive_shop/walk-in-shop.glb") as PackedScene
			if not exterior: return false
			var art = load("res://game/beach_art/island_dive_shop/island_dive_art.gd").install(_services,exterior)
			if not art: return false
			dive_shop = load("res://game/scuba/island_shop.gd").new()
			dive_shop.setup(town,_services.get_node("Shops/DiveShop"),art)
		3: load("res://game/beach_art/island_promenade/island_promenade.gd").install(pier)
		4:
			_fishing = part("Fishing")
			if not _fishing: return false
			var display = _fishing.get_node("FishingPier/FinnDisplay")
			_play_animation(display.get_node("Finn"),"holding-right")
			var rod = load("res://game/beach_art/pier_spinning_rod/finn_rod_display.gd").new()
			display.add_child(rod)
			rod.bind(display)
		5: load("res://game/beach_art/finn_fishing_pier/finn_fishing_pier_art.gd").install(_fishing)
		6:
			_charter = part("Charter")
			if not _charter: return false
		7: load("res://game/beach_art/deep_sea_charters/deep_sea_charter_art.gd").install(_charter)
		8:
			var scenery := part("Cove")
			if not scenery: return false
			var net := get_node_or_null("/root/WillowbrookBrowserSession")
			for piece: MeshInstance3D in scenery.find_children("*","MeshInstance3D",true,false):
				if piece.material_override is ShaderMaterial:
					piece.material_override.set_shader_parameter("coast_inverse",global_transform.affine_inverse())
					if net and "world_light" in net and net.world_light.active:
						net.world_light.tint_coast(piece.material_override)
		9:
			if not part("Horizon"): return false
		10:
			_activity_script = load("res://game/beach_activities.gd")
			if not _activity_script: return false
		11: _fishing_parts.append(load("res://game/fishing_game.gd"))
		12: _fishing_parts.append(load("res://game/fishing_guide.gd"))
		13: _fishing_parts.append(load("res://game/fishing_reel_meter.gd"))
		14: _fishing_parts.append(load("res://game/fishing_landing.gd"))
		15: _fishing_parts.append(load("res://game/photo_book_ui.gd"))
		16: _fishing_parts.append(load("res://game/scuba/reef_photos.gd"))
		17: _fishing_parts.append(load("res://game/fish_art/Clownfish.glb"))
		18:
			_ui_script = load("res://game/beach_fishing_ui.gd")
			if not _ui_script: return false
			_fishing_parts.clear()
		19:
			for sign: Label3D in find_children("*","Label3D",true,false):
				sign.visibility_range_end = 42. if sign.font_size>=72 else 32.
				sign.visibility_range_end_margin = 2.
			process_physics_priority = -20
	return true


func enter() -> void:
	town.beach = true
	town.beach_scenery = self
	town.beach_activities = _activity_script.new()
	town.beach_activities.recovery.coast = global_transform
	var canvas: CanvasLayer = town.get_node("WorldHUD")
	var before := canvas.get_children()
	var help := Label.new()
	help.name = "ZoneHelp"
	canvas.add_child(help)
	var ui = _ui_script.new()
	ui.name = "BeachFishing"
	town.add_child(ui)
	ui.global_transform = global_transform
	town.fishing_ui = ui
	ui.setup(town.player,self,canvas,town.arena_avatar,town.arena_animation,town.profile)
	ui.dialog_opened.connect(town._on_beach_dialog_opened)
	ui.dialog_closed.connect(town._on_beach_dialog_closed)
	for item in canvas.get_children():
		if not before.has(item): _controls.append(item)
	town._resize_world_hud.call()
	_active = true
	_refresh()


func leave() -> void:
	_active = false
	town.fishing_ui.queue_free()
	town.fishing_ui = null
	town.beach_activities = null
	town.beach_scenery = null
	town.beach = false
	for item in _controls:
		if is_instance_valid(item): item.queue_free()
	_controls.clear()
	town.get_node("WorldHUD/ZoneTitle").hide()
	town._resize_world_hud.call()


func _process(_delta: float) -> void:
	if _active and _last_check.distance_squared_to(town.player.global_position)>1.:
		_refresh()


func _refresh() -> void:
	_last_check = town.player.global_position
	var at := to_local(_last_check)
	var d := Vector2(at.x-32.,at.z+8.).length()
	if not _boats_root and d<39.:
		_boats_root = part("Boats")
		for boat in _boats_root.get_node("MooredBoats").get_children():
			boat.sync_to_physics = false
			var hull := CollisionShape3D.new()
			hull.name = "WalkableHull"
			hull.shape = _shapes[boat.name]
			boat.add_child(hull)
			_boats.append(boat)
			_boat_anchors.append(Vector2(boat.position.y,boat.rotation.z))
		arrivals += 1
	elif _boats_root and d>50.:
		_boats.clear()
		_boat_anchors.clear()
		_boats_root.queue_free()
		_boats_root = null
		departures += 1
