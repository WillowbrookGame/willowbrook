extends Node3D
## The Library has a physical doorway. Keep its shell and collision
## resident and stage the room only when the player opens the door.
const MOTION := preload("res://game/interiors/walk_door.gd")
const DOOR := Vector3(-1.33,0,2.835)
const STEPS := [
	"res://game/library/interior_art/walk-in-woodwork.glb",
	"res://game/avatars/neighbors/librarian.glb",
	"res://game/library/shelving_art/returns-cart.glb",
	"res://game/library/shelving_art/stories-book.glb",
	"res://game/library/shelving_art/nature-book.glb",
	"res://game/interiors/room_data.json",
	"res://game/interiors/housing_placement.gd",
	"res://game/interiors/room_art.gd",
	"res://game/interiors/room_jobs.gd",
	"res://game/interiors/room.gd",
	"res://game/library/room_art.gd",
	"res://game/library/room_layout.tscn",
	"res://game/library/shelving_preview.gd",
	"res://game/library/room.gd",
	"res://game/library/room.tscn",
]
var town
var inside := false
var failed := false
var opening := false
var outward := false
var swing := 0.
var hinge := Node3D.new()
var gate: CollisionShape3D
var room
var _preparing
var hud: CanvasLayer
var pieces: Array[Resource] = []
var _latch_seconds := 0.


func setup(host: Node3D, building: Node3D) -> void:
	town = host
	building.add_child(self)
	hinge.position = DOOR + Vector3.LEFT*.78
	add_child(hinge)
	var leaf := building.get_node("Art/WillowLibraryOriginal").find_child("DoorLeaf",true,false)
	if not leaf:
		failed = true
		return
	leaf.reparent(hinge)
	var solid := building.get_node("SolidBody")
	solid.get_node("CollisionShape3D1").queue_free()
	solid.position = Vector3.ZERO
	solid.collision_layer = 3
	# The original lot was solid. Keep even a closed, unloaded room hollow.
	_wall(solid,-8.53,-8.25,-8.5,2.63)
	_wall(solid,5.59,5.87,-8.5,2.63)
	_wall(solid,-8.53,5.87,-8.5,-8.24)
	_wall(solid,-8.53,-2.12,2.28,2.68)
	_wall(solid,-.54,5.87,2.28,2.68)
	gate = _wall(solid,-2.12,-.54,2.35,2.89)
	_wall(solid,-2.12,-.54,2.26,2.85,2.66)
	# Match the wider wings and rear parapet without editing shared shapes.
	for col: CollisionShape3D in building.get_node("ExteriorSolids").get_children():
		if col.name in ["FrontPediment","BookReturn","LeftGardenTrough","RightGardenTrough"]: continue
		if col.position.y < 4.: continue
		var size: Vector3 = col.shape.size
		if size.x > 9.:
			size.x += 4.4
			col.position.x = -1.33
		elif absf(col.position.x)>5.:
			col.position.x = -1.33+signf(col.position.x)*7.245
		if size.z > 5.:
			size.z += 5.17
			col.position.z -= 2.585
		elif col.position.z < -3.: col.position.z -= 5.17
		elif col.name == "Clerestory":
			size *= Vector3(1.18,1,1.91)
			col.position += Vector3(.28,0,-3.33)
		if col.name == "RoofAndUpperWalls":
			size.y = 1.56
			col.position.y = 4.96
		col.shape = col.shape.duplicate()
		col.shape.size = size


func _wall(body: StaticBody3D, a: float, b: float, c: float, d: float, base := 0.) -> CollisionShape3D:
	var col := CollisionShape3D.new()
	col.shape = BoxShape3D.new()
	col.shape.size = Vector3(b-a,4.2-base,d-c)
	col.position = Vector3((a+b)*.5,(4.2+base)*.5,(c+d)*.5)
	body.add_child(col)
	return col


func _offset() -> Vector3:
	return to_local(town.player.global_position)-DOOR


func _process(_delta: float) -> void:
	if inside or failed or town.changing: return
	if not opening and swing==0. and _offset().length()>25. and room:
		room.queue_free()
		room = null
	if room or not opening: return
	while pieces.size()<STEPS.size():
		var path: String = STEPS[pieces.size()]
		if not ResourceLoader.has_cached(path): break
		var cached := ResourceLoader.get_cached_ref(path)
		if not cached: break
		pieces.append(cached)
	if pieces.size() < STEPS.size():
		var part := load(STEPS[pieces.size()])
		if not part:
			failed = true
			_cancel_loading()
			return
		pieces.append(part)
		return
	if not _preparing:
		_preparing = pieces.back().instantiate()
		_preparing.entrance = self
		# Keep the authored height and send poses in the original room space.
		_preparing.position = Vector3(-1.33,.06,-3.02)
		_preparing.scale = Vector3(.75,1,.75)
		_preparing.hide()
		add_child(_preparing)
		return
	if not _preparing.art:
		_preparing.build_room_art("library",{})
		return
	# The doorway stays solid until the floor, clerk and job are all ready.
	room = _preparing
	_preparing = null
	hud = CanvasLayer.new()
	hud.hide()
	room.add_child(hud)
	room.setup("library",town,town.player,hud)
	room.balance.hide()
	room.notice.position.y = 90
	if room.shelving: room.shelving.set_process(false)
	pieces.clear()
	await get_tree().process_frame
	if is_instance_valid(room): room.show()


func can_open() -> bool:
	var p := _offset()
	return not opening and swing == 0. and absf(p.x)<1.45 and absf(p.z)<2.65 and p.y<2.


func open() -> void:
	if not can_open(): return
	opening = true
	if room:
		room.process_mode = Node.PROCESS_MODE_INHERIT
		room.show()
	outward = inside
	_latch_seconds = 0.


func _cancel_loading() -> void:
	if _preparing:
		_preparing.queue_free()
		_preparing = null
	pieces.clear()
	opening = false
	swing = 0.
	hinge.rotation.y = 0.


# Ease the shoulder in through the physical gap. Keep the usual camera
# collision sweep and let the arm expand again once clear of the jamb.
func guide_camera(arm: Vector3) -> Vector3:
	return MOTION.guide_camera(arm,town.look_shoulder,_offset().z,outward)


func _in_sweep(p: Vector3) -> bool:
	return absf(p.x)<1.15 and absf(p.z)<1.96 and p.y<2.55


func _physics_process(delta: float) -> void:
	if not opening and swing == 0. and not inside: return
	var p := _offset()
	if not room:
		if p.length()>3.:
			_cancel_loading()
			return
		_latch_seconds += delta
		var done := pieces.size()
		if _preparing:
			done += 1
			if _preparing.art: done += 1
		swing = MOTION.latch_amount(done,STEPS.size()+2)
		hinge.rotation.y = smoothstep(0.,1.,swing)*PI*.5
		return
	if not inside and p.z<-.58 and absf(p.x)<1. and p.y<2.65:
		_cross(true)
	elif inside and p.z>.08:
		_cross(false)
	var occupied := _in_sweep(p)
	var pets = town.outdoor_pets
	if pets and pets.following():
		occupied = occupied or _in_sweep(to_local(pets._outside.global_position)-DOOR)
	if outward != inside and not town.first_person and p.length()<4.:
		var eye := to_local(town.camera.global_position)-DOOR
		occupied = occupied or (eye.z>-.6 if inside else eye.z<.08)
	if opening and not occupied and (outward != inside or p.length()>2.7):
		opening = false
	elif not opening and swing>.82 and occupied:
		opening = true
	swing = MOTION.advance(swing,opening,not outward and not inside,_latch_seconds,delta)
	hinge.rotation.y = smoothstep(0.,1.,swing)*PI*.5*(-1. if outward else 1.)
	gate.disabled = swing>.82
	if swing==0. and not inside:
		# The physical room stays nearby for a quick return. The facade
		# provides the closed view until the next interaction.
		room.hide()
		room.process_mode = Node.PROCESS_MODE_DISABLED


func _cross(enter: bool) -> void:
	inside = enter
	town.room = room if enter else null
	town.room_id = "library" if enter else ""
	town.indoor = enter
	hud.visible = enter
	if room.shelving:
		room.shelving.set_process(enter)
		if room.shelving.carried: room.shelving.carried.visible = enter
	if town.backpack: town.backpack.launcher.visible = not enter and town.backpack._available()
	var net := get_node_or_null("/root/WillowbrookBrowserSession" if OS.has_feature("web") else "/root/WillowbrookSession")
	if net: net.cross_library(town,room if enter else null)
