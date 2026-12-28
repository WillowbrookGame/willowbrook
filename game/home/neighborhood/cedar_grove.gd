extends Node3D
## The west edge of Town meets block 0. Keep door and driveway markers local.
const ORIGIN := Vector3(-144,0,-12)
const EDGE := -79.2
const MAPLE_OFFSET := Vector3(-134,0,0)
const BEND := EDGE + MAPLE_OFFSET.x
const SPUR := -8.
const LOOP := 58.
const SPLIT := 26.
const PLAY := "res://game/activities/playground_art/"
const MAPLE_ART := "res://game/town_assets/town-road-art/maple-road-art.glb"
var maple_enabled := "--maple-hollow" in OS.get_cmdline_user_args()
var maple
var current := 0
var offset := 0
var bend: Node3D
var grove
var last_visible := -1
var skyline := preload("res://game/town_skyline.gd").new()
const ROOT := "res://game/home/neighborhood/"
const ORDER := [3,7,2,6,1,5,0,4]
var town
var home
var account
var known := false
var rows: Array = []
var block: Node3D
var lots := {}
var markers := {}
var yards
var pending: Array = []
var lane: Node3D
var roads: Node3D
const ROAD_ART := preload("res://game/town_assets/town-road-art/town_road_art.gd")
const CEDAR_ROADS := preload("res://game/town_assets/town-road-art/cedar-road-art.glb")
const LOT_FACADE := preload("res://game/home/neighborhood/lot_facade.gd")
# Single-threaded Web builds load dependent GLBs synchronously. Hold them
# until the street has its own references, one import per approach frame.
const PARK_PARTS := [PLAY+"willow-slide.glb",PLAY+"willow-swing-frame.glb",PLAY+"willow-swing-seat.glb"]
const PARTS := [
	"res://game/trees/ridge-cedar.glb",
	"res://game/town_assets/tiny-homely/mailbox.gltf",
	"res://game/trees/sun-maple.glb",
	ROOT+"neighborhood_lot.tscn",
	"res://game/park/green_art/park-bench.glb",
	"res://game/park/green_art/park-oak.glb",
	ROOT+"driveway_art/neighborhood-driveway.glb",
	ROOT+"neighborhood_block.tscn",
]
var imports: Array[Resource] = []
var dressing := 0

func setup(host,doors) -> void:
	town = host
	home = doors
	account = home.account
	position = ORIGIN
	lane = town.get_node("NeighborhoodLane")

# Keep the gate junction and approach visible when the houses stream out.
# The standalone neighborhood and Town without Cedar still use the old lane.
func _roads(active: bool) -> void:
	if active and not roads:
		roads = CEDAR_ROADS.instantiate()
		ROAD_ART.apply_palette(roads)
		add_child(roads)
		for part in ["ParkStreet","Turnaround","Frontages"]: roads.get_node(part).hide()
	if roads: roads.visible = active
	for part in ["Junction","RoadOut","RoadBeyond","RoadIntoHills"]:
		lane.get_node(part).visible = not active


func inside() -> bool:
	return known and account.zone=="neighborhood"

func all_connected() -> bool:
	return account.neighborhood_count() <= (2 if maple else 1)


func street_position(world: Vector3) -> Vector3:
	var pos := to_local(world) - (MAPLE_OFFSET if current==1 else Vector3.ZERO)
	pos.x = address_x(pos.x)
	if on_loop(world):
		var depth := pos.z - (LOOP if current==1 else -LOOP)
		pos.z = depth - clampf(depth*2./3.,-12.,12.)
	else:
		pos.z = address_z(pos.x,pos.z,current==1)
	return pos


func on_loop(world: Vector3) -> bool:
	return (world.z-ORIGIN.z)*(1 if current==1 else -1)>=SPLIT


func _center() -> float:
	return LOOP if offset else -LOOP


# Leave an extra 16 m between the two middle lots, on both sides of
# the through road. Every door and parking space keeps its saved address.
static func street_x(x: float) -> float:
	return x+SPUR+8.*clampf(x/1.5,-1.,1.)


static func address_x(x: float) -> float:
	var u := x-SPUR
	return u-8.*clampf(u/9.5,-1.,1.)


static func sweep(x: float) -> float:
	return 8.5*smoothstep(0.,1.,(27.-absf(x))/21.)


static func street_z(x: float, z: float, hollow: bool) -> float:
	var side := -1. if hollow else 1.
	return z+side*sweep(x)*(1.-.16*clampf(-side*z-6.,0.,5.))


static func address_z(x: float, z: float, hollow: bool) -> float:
	var side := -1. if hollow else 1.
	var arc := sweep(x)
	var at := side*z
	if at>=arc-6.: return z-side*arc
	if at<=.2*arc-11.: return z-side*.2*arc
	return side*((at-arc+6.)/(1.+.16*arc)-6.)


func maple_ready() -> bool:
	return maple!=null and maple.block!=null and maple.dressing==3


func publish_maple(next: Array) -> void:
	if not maple_enabled: return
	if not maple:
		# The server sends these rows only after committing block 1. Reuse
		# the lot installer, but let the parent own movement and streaming.
		maple = get_script().new()
		maple.name = "MapleHollow"
		maple.offset = 8
		maple.grove = self
		maple.setup(town,home)
		maple.position = MAPLE_OFFSET
		add_child(maple)
		maple.set_process(false)
		var hills: Node = town.get_node("TownLayout/TownScenery/Hills")
		hills.get_node("Skyline06").position.x = -406.
		hills.get_node("Skyline07").position.x = -399.
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -370.
	maple.publish(next)


func _markers() -> void:
	if offset:
		grove._markers()
		return
	var combined := markers.duplicate()
	if maple: combined.merge(maple.markers)
	town.home_lot.set_street_markers(combined)


func _extension(at: Vector3) -> void:
	if not maple: return
	if at.x > -105. and not on_loop(at):
		if maple.block or not maple.imports.is_empty():
			maple._release()
			last_visible = -1
			_lawn(false)
			roads.get_node("Turnaround").show()
		return
	if at.x < -124. or maple.block:
		maple._stream()
		if maple_ready() and not maple.bend.visible:
			# Swap the ring only after both solid floors and all doors exist.
			roads.get_node("Turnaround").hide()
			_lawn(true)
			maple.bend.show()
			maple.roads.show()
			maple.block.show()


func publish(next: Array) -> void:
	if known and rows==next: return
	if not known and not offset:
		_roads(true)
		# Set the skyline once. Streaming the nearby houses must not move mountains.
		var hills: Node = town.get_node("TownLayout/TownScenery/Hills")
		hills.get_node("Skyline06").position.x = -272.
		hills.get_node("Skyline07").position.x = -265.
		hills.get_node("Skyline08").position.z = -152.
		town.get_node("BalloonFestival").cedar_backdrop.hide()
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -236.
	known = true
	if not offset: lane.get_node("Board/Name").text = "NEIGHBORHOODS"
	rows = next.duplicate(true)
	for slot in lots:
		var lot: Node3D = lots[slot]
		var row: Dictionary = rows[slot]
		if lot.get_meta("variant","starter")!=row.variant:
			_replace(slot)
		else:
			town.TOWN_LAYOUT.HOUSE_PAINT.apply_to(lot,row.paint)
			home.cedar_status(offset+slot,lot,row.occupied)
	if yards: _refresh_yards()

func _process(_delta: float) -> void:
	if offset or not known or town.indoor: return
	skyline.update(town.get_node("TownLayout"), inside() and not town.changing and town.cedar_enabled(), town.player.global_position.x)
	if town.changing: return
	var at: Vector3 = town.player.global_position
	if account.zone not in ["town","neighborhood"]: return
	if not town.cedar_enabled():
		if at.x<EDGE: town.player.global_position = Vector3(-75,.05,-12)
		_release()
		var hills: Node = town.get_node("TownLayout/TownScenery/Hills")
		hills.get_node("Skyline06").position.x = -124.
		hills.get_node("Skyline07").position.x = -115.
		hills.get_node("Skyline08").position.z = -84.
		town.get_node("BalloonFestival").cedar_backdrop.show()
		lane.get_node("Board/Name").text = "NEIGHBORHOOD"
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -87.
		_roads(false)
		if maple:
			maple.queue_free()
			maple = null
		known = false
		return
	if at.x> -23 or (not inside() and absf(at.z+12)>51):
		if block or not imports.is_empty(): _release()
		return
	if block or (at.x < -34 and absf(at.z+12)<33): _stream()
	if not block: return
	_extension(at)
	if maple_ready():
		# Keep both sides near the bend. Distant lots do not submit meshes.
		var section := 0 if at.x> -129. or at.z< -40. else (2 if at.x< -291. or at.z>16. else 1)
		if section!=last_visible:
			block.get_node("Lots").visible = section!=2
			maple.block.get_node("Lots").visible = section!=0
			last_visible = section
	if at.x< -64 and (inside() or absf(at.z+12)<31) and not town.player.trail_boundary.is_valid():
		town.player.trail_boundary = constrain
	elif (at.x> -62 or (not inside() and absf(at.z+12)>32)) and town.player.trail_boundary==constrain:
		town.player.trail_boundary = Callable()
	# A walker can also approach along the old Town limit at x = -80.
	# Only the road opening leads into the block.
	if not inside() and at.x<EDGE and at.x>=-80.01 and absf(at.z+12)>5.4:
		town.player.global_position.x = EDGE+.01
		return
	if not (account.town_vehicle_state().get("self") is Dictionary):
		# A player standing just west of the old ring keeps their address
		# until they actually move through the new opening.
		var next := current
		if not maple_ready() or at.x>=BEND:
			next = 0
		elif absf(at.z+12)<=5.4:
			next = 1
		if next!=current:
			current = next
			account.cross_block(town)
	account.cross_cedar(town,at.x<EDGE)


func _stream() -> void:
	if not block:
		if not offset and imports.size()<PARK_PARTS.size():
			imports.append(load(PARK_PARTS[imports.size()]))
		elif imports.size()<PARTS.size()+(0 if offset else PARK_PARTS.size()):
			imports.append(load(PARTS[imports.size()-(0 if offset else PARK_PARTS.size())]))
		elif offset and imports.size()==PARTS.size():
			imports.append(load(MAPLE_ART))
		else:
			_build()
		return
	if not pending.is_empty():
		var slot: int = ORDER[8-pending.size()]
		var lot: Node3D = pending.pop_front()
		_install(slot,lot)
		if pending.is_empty():
			_refresh_yards()
			_markers()
	elif dressing<3:
		match dressing:
			0: roads.get_node("Frontages").show()
			1:
				if offset: _maples()
				else: _plant()
			2:
				if not offset: _play_green()
				imports.clear()
		dressing += 1


func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	if previous.x>=EDGE and (absf(next.z+12)>5.4 or not pending.is_empty()):
		next.x = maxf(next.x,EDGE+.01)
	elif previous.x<EDGE:
		if maple_ready():
			next.x = maxf(next.x,ORIGIN.x+MAPLE_OFFSET.x-70.)
			if absf(next.z+12)>5.4:
				if current==0:
					next.x = maxf(next.x,minf(previous.x,BEND+.01))
				else:
					next.x = minf(next.x,BEND-.01)
		else:
			next.x = maxf(next.x,ORIGIN.x-70.)
		var x := next.x-ORIGIN.x-(MAPLE_OFFSET.x if current==1 else 0.)
		var depth := (next.z-ORIGIN.z)*(1 if current==1 else -1)
		# Each street opens only at its sign. Guide walkers back toward
		# the spur at the belt of trees instead of through rear gardens.
		if absf(x-SPUR)>6. and depth>13. and depth<SPLIT:
			var before := (previous.z-ORIGIN.z)*(1 if current==1 else -1)
			if before<=13.: depth=13.
			elif before>=SPLIT: depth=SPLIT
			else: next.x += clampf(x-SPUR,-6.,6.)-(x-SPUR)
		depth = clampf(depth,-28.-sweep(address_x(x)),LOOP+40.)
		next.z = ORIGIN.z + depth*(1 if current==1 else -1)
		if absf(next.z+12)>5.4: next.x = minf(next.x,EDGE-.01)
	if next.x>=EDGE: next.z = clampf(next.z,-bounds.y,bounds.y)
	return next

func _build() -> void:
	var scene := imports[-2 if offset else -1] as PackedScene
	block = scene.instantiate()
	if offset:
		block.hide()
		roads = (imports.back() as PackedScene).instantiate()
		ROAD_ART.apply_palette(roads)
		bend = roads.get_node("CedarLink")
		bend.position = -MAPLE_OFFSET
		bend.hide()
		var pond := roads.get_node("DuckPond") as Node3D
		pond.position = POND
		pond.scale = Vector3(1.45,1,1.18)
		roads.hide()
		add_child(roads)
	else:
		roads.get_node("ParkStreet").show()
		roads.get_node("Turnaround").show()
	# The connected street uses one batch for eight curved aprons.
	block.get_node("Driveways").hide()
	roads.get_node("Frontages").hide()
	var floor_shape := block.get_node("Ground/Collision") as CollisionShape3D
	var ground := floor_shape.shape.duplicate() as BoxShape3D
	ground.size = Vector3(138,1,148)
	floor_shape.position.x = -2.
	block.get_node("TurnaroundPark").position.x = street_x(-46.)
	floor_shape.position.z = signf(_center())*31.
	floor_shape.shape = ground
	dressing = 0
	var street := block.get_node("Lots")
	var all := street.get_children()
	for slot in ORDER:
		street.remove_child(all[slot])
		pending.append(all[slot])
	for part in ["Streets","NorthWalk","SouthWalk","TurnaroundPark/Road"]:
		block.get_node(part).hide()
	block.get_node("Ground/Grass").position.y = .005
	block.get_node("Arrival/TownReturn/TownReturnSign").text = "Town â†’"
	add_child(block)
	yards = load("res://game/progression/yard_visuals.gd").new()
	block.add_child(yards)
	# Keep the horizon behind the playable ground, including views from the car.
	var lawn := block.get_node("Ground/Grass") as MeshInstance3D
	lawn.scale = Vector3(2,1,4.25)
	# Span both offsets so no sky shows through past the corner lots.
	lawn.position.x = -19.
	if offset:
		# Meet the Cedar lawn without coplanar grass. The ground bodies
		# overlap slightly at the seam so a walker always has support.
		lawn.position.x = -23.2
		block.get_node("Arrival").hide()


func _lawn(extended: bool) -> void:
	var lawn := block.get_node("Ground/Grass") as MeshInstance3D
	lawn.scale.x = 138./88. if extended else 2.
	lawn.position.x = -.2 if extended else -19.
	# Hiding the cap also retires its bench collisions. The straight
	# replacement is only exposed once both neighborhoods are ready.
	var island := block.get_node("TurnaroundPark")
	island.visible = not extended
	for bench in ["GreenBench1","GreenBench2"]:
		island.get_node(bench+"/Solid/Collision").set_deferred("disabled",extended)

func _install(slot: int, lot: Node3D) -> void:
	block.get_node("Lots").add_child(lot)
	# Derive every placement from its address, even for replacement models.
	var side := -1. if slot<4 else 1.
	var col := -27.+18.*(slot%4)
	lot.position = Vector3(street_x(col),lot.position.y,_center()+side*28.)
	var pad := block.get_node("Driveways").get_child(slot) as Node3D
	pad.position = Vector3(street_x(col+6.9),pad.position.y,_center()+side*22.6)
	var path := lot.get_node("FrontPath") as MeshInstance3D
	path.scale.z = 7.6/5.6
	path.position.z = 7.4
	lots[slot] = lot
	var row: Dictionary = rows[slot]
	LOT_FACADE.apply(lot,row.variant,row.paint)
	var model := lot.get_node("StarterExterior" if row.variant=="starter" else "UpgradedFacade")
	home.bind_cedar(offset+slot,lot,model)
	home.cedar_status(offset+slot,lot,row.occupied)
	markers[6+offset+slot] = {"mailbox":lot.get_node("Mailbox").global_position,"yard":lot.get_node("Yard").global_position}
	var label := Label3D.new()
	label.text = "Lot %d" % (slot+1)
	label.font_size = 36
	label.pixel_size = .005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.visibility_range_begin = 4.0
	label.visibility_range_end = 19.
	lot.add_child(label)
	label.position = lot.get_node("Mailbox").position+Vector3.UP*1.21

func _replace(slot: int) -> void:
	var old: Node3D = lots[slot]
	if home.plot==6+offset+slot and home.link.id=="home": home.cancel("The house has changed.")
	var lot: Node3D = load(ROOT+"neighborhood_lot.tscn").instantiate()
	lot.transform = old.transform
	lot.set_meta("lot",slot)
	old.get_parent().remove_child(old)
	old.queue_free()
	home.signs.erase(6+offset+slot)
	_install(slot,lot)
	_markers()

func _refresh_yards() -> void:
	yards.configure_neighborhood(lots)
	var flags := []
	for row in rows:
		var data: Dictionary = row.duplicate()
		data.plot = int(row.lot)
		flags.append(data)
	yards.update_rows(flags)

func _release() -> void:
	if maple: maple._release()
	current = 0
	if offset and roads:
		roads.queue_free()
		roads = null
		bend = null
	last_visible = -1
	if town.player.trail_boundary==constrain: town.player.trail_boundary = Callable()
	home.clear_cedar(6+offset)
	for lot in pending: lot.free()
	pending.clear()
	lots.clear()
	markers.clear()
	_markers()
	yards = null
	if block: block.queue_free()
	block = null
	imports.clear()
	if roads:
		for part in ["ParkStreet","Turnaround","Frontages"]: roads.get_node(part).hide()

func _exit_tree() -> void:
	for lot in pending: lot.free()
	pending.clear()

func target() -> Dictionary:
	if current==1 and maple: return maple.target()
	var id: int = home.plot
	if not lots.has(id-6-offset): return {}
	var anchor: Vector3 = lots[id-6-offset].get_node("Door").global_position
	if not town._near_at(anchor,2.75): return {}
	return {"id":"home","plot":id,"at":anchor,"guest":int(account.saved_home().get("plot",-1))!=id}

func _plant() -> void:
	var pine := load("res://game/trees/ridge-cedar.glb") as PackedScene
	for side in [-1,1]:
		for x in [-34,-25,-18,-12,-5,4,11,18,24,32,38,46,55]:
			var tree := pine.instantiate() as Node3D
			block.add_child(tree)
			tree.position = Vector3(street_x(x),0,street_z(x,side*(17.+cos(x)*2.),false))
			tree.scale *= 7.+2.*sin(x)
		for x in [-35,-25,-18,-10,-2,7,17,26,36,46]:
			if side==1 and abs(x)<4: continue
			var pine_tree := pine.instantiate() as Node3D
			block.add_child(pine_tree)
			pine_tree.position = Vector3(street_x(x),0,_center()+side*(37+sin(x)))
			pine_tree.scale *= 9.+cos(x)*2.
		for x in [-31,-22,-16,15,21,33]:
			var shade := pine.instantiate() as Node3D
			block.add_child(shade)
			shade.position = Vector3(x+SPUR,0,_center()+side*3.5)
			shade.scale *= 6.+cos(x)
	_gate()


const POND := Vector3(SPUR,0,LOOP)

func _maples() -> void:
	var shore := StaticBody3D.new()
	var bank := CollisionShape3D.new()
	var shape := ConvexPolygonShape3D.new()
	var rim := PackedVector3Array()
	for i in 20:
		var a := TAU*i/20.
		for y in [0.,1.6]: rim.append(Vector3(6.85*cos(a),y,4.1*sin(a)))
	shape.points = rim
	bank.shape = shape
	shore.add_child(bank)
	shore.position = POND
	block.add_child(shore)
	_gate()


func _gate() -> void:
	var sign := lane.duplicate() as Node3D
	sign.name = "LoopArch"
	for part in ["Junction","RoadOut","RoadBeyond","RoadIntoHills"]:
		sign.get_node(part).free()
	sign.rotation.y = PI if offset else 0.
	sign.position = Vector3(SPUR,0,signf(_center())*7)
	sign.get_node("LeftPost").position.x = -4.1
	sign.get_node("RightPost").position.x = 4.1
	sign.get_node("Board").scale.x = 1.23
	sign.get_node("Board/Name").text = "MAPLE HOLLOW" if offset else "CEDAR GROVE"
	var back := sign.get_node("Board/Name").duplicate() as Label3D
	back.rotation.y = PI
	back.position.z *= -1.
	sign.get_node("Board").add_child(back)
	sign.show()
	block.add_child(sign)
	var pointer := Label3D.new()
	pointer.text = "← Maple Hollow" if offset else "Cedar Grove →"
	pointer.position = Vector3(SPUR+7.,2.25,signf(_center())*1.4)
	pointer.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pointer.outline_size = 10
	pointer.modulate = Color("fff1c1")
	pointer.font_size = 43
	pointer.pixel_size = .007
	pointer.visibility_range_end = 40.
	block.add_child(pointer)
	for end in [-1,1]:
		var bench := block.get_node("TurnaroundPark/GreenBench1").duplicate() as Node3D
		bench.position = Vector3(-46. if end<0 else 36.,.04,_center())
		bench.rotation.y = end*PI/2
		block.add_child(bench)


func _play_green() -> void:
	# The equipment is scenery. The interactive rides stay at Town's park.
	var slide := (imports[0] as PackedScene).instantiate() as Node3D
	block.add_child(slide)
	slide.position = Vector3(SPUR-2,.07,_center()-1.)
	slide.scale *= .85
	var swing := (imports[1] as PackedScene).instantiate() as Node3D
	block.add_child(swing)
	swing.position = Vector3(SPUR+2,.07,_center())
	var seat := (imports[2] as PackedScene).instantiate() as Node3D
	swing.add_child(seat)
	seat.position.y = 3.47
	_obstacle(slide,Vector3(0,.9,1.2),Vector3(1.6,1.8,5.3))
	_obstacle(swing,Vector3(0,.65,0),Vector3(3.8,1.3,1.3))
	var green := Node3D.new()
	green.name = "Hopscotch"
	block.add_child(green)
	green.position = Vector3(SPUR-12,.04,_center()+2.8)
	green.rotation.y = -PI/2
	var palette := ["f9bd57","6ecac2","f68472","85a4e6"]
	var n := 0
	for row in 7:
		for column in ([-.45,.45] if row%2 else [0.]):
			var step := Node3D.new()
			green.add_child(step)
			step.position = Vector3(column,0,-.92*row)
			home.door._block(step,Vector3.ZERO,Vector3(.86,.022,.86),Color(palette[n%4]))
			n += 1
			var number := Label3D.new()
			number.position.y = .017
			number.rotation.x = -PI/2
			number.text = str(n)
			number.font_size = 54
			number.pixel_size = .009
			number.visibility_range_end = 15.
			step.add_child(number)

func _obstacle(asset: Node3D, at: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var box := BoxShape3D.new()
	box.size = size
	var solid := CollisionShape3D.new()
	solid.shape = box
	body.add_child(solid)
	body.position = at
	asset.add_child(body)
