extends Node3D
## One physical doorway on the connected Island. The room origin preserves
## the original Dive Shop coordinates for the network and display cases.
const DOOR := Vector3(.85,0,3.63)
const ROOM := Vector3(-1.35,.04,-1.45)
const MOTION := preload("res://game/interiors/walk_door.gd")
const LOAD_STEPS := [
	"res://game/scuba/shop_art/walk-in-interior.glb",
	"res://game/avatars/neighbors/dive-master.glb",
	# Prize shelves share the scripts that build each set of collectibles.
	"res://game/scuba/dolphin.gd",
	"res://game/scuba/moon_jelly.gd",
	"res://game/scuba/pockets.gd",
	"res://game/scuba/storm_art.gd",
	"res://game/scuba/kestrel.gd",
	"res://game/scuba/octopus.gd",
	"res://game/scuba/manta.gd",
	"res://game/scuba/cavern_art.gd",
	"res://game/scuba/race_art.gd",
	"res://game/scuba/reef_events.gd",
	"res://game/scuba/reef_rotation.gd",
	"res://game/scuba/prism_path.gd",
	"res://game/scuba/canyon_log.gd",
	"res://game/scuba/city_log.gd",
	"res://game/scuba/nursery_log.gd",
	"res://game/scuba/deep_log.gd",
	"res://game/scuba/night_log.gd",
	"res://game/scuba/coral_rewards.gd",
	"res://game/scuba/race_records.gd",
	"res://game/scuba/shop_art/reef-vitrine.glb",
	"res://game/scuba/shop_art/sunfin-medal.glb",
	"res://game/scuba/shop_art/rose-spiral.glb",
	"res://game/scuba/shop_art/jade-spire.glb",
	"res://game/scuba/shop_art/sunset-fan.glb",
	"res://game/scuba/nursery_art.gd",
	"res://game/scuba/prize_case.gd",
	"res://game/scuba/prize_case.tscn",
	"res://game/scuba/aquarium.gd",
	"res://game/scuba/shop_layout.tscn",
	"res://game/scuba/departure.gd",
	"res://game/home/reef_tank.gd",
	"res://game/scuba/dive_locker.gd",
	"res://game/scuba/aquarium_panel.gd",
	"res://game/scuba/prize_gallery.gd",
	"res://game/scuba/shop.gd",
	"res://game/scuba/shop.tscn",
]
var town
var hinge := Node3D.new()
var gate: CollisionShape3D
var shop
var pieces: Array[Resource] = []
var inside := false
var opening := false
var swing := 0.
var _outward := false
var failed := false
var _latch_seconds := 0.


func setup(host, building: Node3D, art: Node3D) -> void:
	town = host
	building.add_child(self)
	hinge.position = DOOR + Vector3.LEFT*.905
	add_child(hinge)
	var leaf := art.get_node("DoorLeaf") as Node3D
	leaf.reparent(hinge)
	for child in art.get_children():
		if child is Label3D and child.text == "REEF TRIPS":
			child.reparent(hinge)
	var body := building.get_node("SolidBody") as StaticBody3D
	# Replace the solid lot with perimeter walls. Keep the door solid until
	# both the floor and the frame behind it are installed.
	body.get_node("BoxCollision").queue_free()
	_wall(body,-7.79,-7.60,-7.24,3.6)
	_wall(body,5.,5.20,-7.24,3.6)
	_wall(body,-7.79,5.20,-7.24,-7.02)
	_wall(body,-7.79,-.08,3.,3.62)
	_wall(body,1.78,5.20,3.,3.62)
	gate = _wall(body,-.08,1.78,3.02,3.67)
	var top := _wall(body,-.08,1.78,3.,3.62)
	top.position.y = 1.42
	top.shape.size.y = 2.44


func _wall(body: StaticBody3D, a: float, b: float, c: float, d: float) -> CollisionShape3D:
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(b-a,5.3,d-c)
	collider.shape = box
	collider.position = Vector3((a+b)*.5,0,(c+d)*.5)
	body.add_child(collider)
	return collider


func _process(_delta: float) -> void:
	if inside or failed or town.changing: return
	if shop:
		if not opening and swing==0. and _offset().length()>26.:
			shop.queue_free()
			shop = null
		return
	# The visible shell and gate are enough for a walk past the shop.
	# Only retain shared assets after the player requests entry.
	if not opening: return
	while pieces.size()<LOAD_STEPS.size():
		var path: String = LOAD_STEPS[pieces.size()]
		if not ResourceLoader.has_cached(path): break
		var cached := ResourceLoader.get_cached_ref(path)
		if not cached: break
		pieces.append(cached)
	if pieces.size()<LOAD_STEPS.size():
		var part := load(LOAD_STEPS[pieces.size()])
		if not part:
			failed = true
			_cancel_loading()
			return
		pieces.append(part)
		return
	shop = pieces.back().instantiate()
	shop.hide()
	shop.position = ROOM
	add_child(shop)
	shop.setup("dive_shop",town,town.player,town.get_node("WorldHUD"),pieces.front())
	pieces.clear()
	# Separate the aquarium water and the first room draw from instancing.
	var tank: Node3D = shop.get_node("DiveShopLayout/ReefAquarium")
	tank.hide()
	await get_tree().process_frame
	if not is_instance_valid(shop): return
	shop.show()
	await get_tree().process_frame
	if is_instance_valid(tank): tank.show()


func _offset() -> Vector3:
	return to_local(town.player.global_position)-DOOR


func near_door() -> bool:
	var p := _offset()
	return absf(p.x)<1.65 and absf(p.z)<2.95 and p.y<2.1


func prompt() -> String:
	if town._world_input_blocked() or town.changing or town._beach_is_sliding(): return ""
	if near_door():
		if opening or swing>0.: return ""
		return "Open door" if inside else "Open Dive Shop"
	return shop.interaction_prompt() if inside else ""


func interact() -> void:
	if prompt().is_empty(): return
	if not near_door():
		shop.interact()
		return
	if town.fishing_ui.game.equipped: town.fishing_ui.put_away()
	if shop:
		shop.process_mode = Node.PROCESS_MODE_INHERIT
		shop.show()
	_outward = inside
	_latch_seconds = 0.
	opening = true


func _cancel_loading() -> void:
	pieces.clear()
	opening = false
	swing = 0.
	hinge.rotation.y = 0.


func guide_camera(arm: Vector3) -> Vector3:
	return MOTION.guide_camera(arm,town.look_shoulder,_offset().z,_outward)


func _physics_process(delta: float) -> void:
	if not opening and swing==0. and not inside: return
	var p := _offset()
	if not shop:
		if not near_door():
			_cancel_loading()
			return
		_latch_seconds += delta
		swing = MOTION.latch_amount(pieces.size(),LOAD_STEPS.size())
		hinge.rotation.y = smoothstep(0.,1.,swing)*PI*.5
		return
	if not inside and p.z<-.76 and absf(p.x)<1.05 and p.y<2.2:
		_cross(true)
	elif inside and p.z>.18:
		_cross(false)
	var crossed := inside!=_outward
	var in_path := absf(p.x)<1.36 and p.z> -1.15 and p.z<.56
	var in_sweep := absf(p.x)<1.33 and absf(p.z)<2.22
	# Leave the physical gap clear until the shoulder camera follows.
	if crossed and not town.first_person and p.length()<4.:
		var eye := to_local(town.camera.global_position)-DOOR
		in_sweep = in_sweep or (eye.z>-.76 if inside else eye.z<.18)
	if opening and not in_path and not in_sweep and (crossed or not near_door()):
		opening = false
	elif not opening and swing>0. and in_path:
		opening = true
	swing = MOTION.advance(swing,opening,not _outward and not inside,_latch_seconds,delta)
	hinge.rotation.y = smoothstep(0.,1.,swing)*PI*.5*(-1. if _outward else 1.)
	gate.disabled = swing>.82
	if swing==0. and not inside:
		# The physical room stays nearby for a quick return. The facade
		# provides the closed view until the next interaction.
		shop.hide()
		shop.process_mode = Node.PROCESS_MODE_DISABLED


func _cross(enter: bool) -> void:
	inside = enter
	town.room = shop if enter else null
	town.room_id = "dive_shop" if enter else ""
	town.indoor = enter
	town.fishing_ui.set_actions_suspended(enter)
	var net := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	if net: net.cross_dive_shop(town,shop if enter else town.ferry_link,enter)
