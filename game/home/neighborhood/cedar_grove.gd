extends Node3D
## The west edge of Town meets block 0. Keep door and driveway markers local.
const LAYOUT := preload("res://game/home/neighborhood/street_layout.gd")
const ORIGIN := LAYOUT.ORIGIN
const EDGE := LAYOUT.EDGE
const STEP := LAYOUT.STEP
const NAMES := preload("res://game/home/neighborhood/neighborhood_names.gd")
const SPUR := -8.
const LOOP := 58.
const SPLIT := 26.
const PLAY := "res://game/activities/playground_art/"
# Use the same surveyed frontage and street palette on both sides.
const ART := ["cedar","maple","fern","birch","birch","fern","maple",
	"fern","birch","maple","fern","maple","birch"]
var first_ready := 0
var joined := false
var art := "cedar"
var maple_enabled := "--maple-hollow" in OS.get_cmdline_user_args()
var extensions: Array = []
var ready_index := 0
var current := 0
var offset := 0
var bend: Node3D
var grove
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
	return account.neighborhood_count() <= 1+extensions.size()


func street_position(world: Vector3) -> Vector3:
	var pos := to_local(world) - STEP*current
	pos.x = address_x(pos.x)
	if on_loop(world):
		var depth := pos.z - (LOOP if current%2==1 else -LOOP)
		pos.z = depth - clampf(depth*2./3.,-12.,12.)
	else:
		pos.z = address_z(pos.x,pos.z,current%2==1)
	return pos


func on_loop(world: Vector3) -> bool:
	return (world.z-ORIGIN.z)*(1 if current%2==1 else -1)>=SPLIT


func _center() -> float:
	return LOOP if offset%16 else -LOOP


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


# An empty array means public ground only. Never fabricate housing records
# for a street that has no lots in the server's address book.
func publish_street(index: int, next: Array) -> void:
	if not maple_enabled: return
	extend_route(index+1)
	extensions[index-1].publish(next)


func extend_route(count: int) -> void:
	if not maple_enabled: return
	while extensions.size()+1<count:
		var index := extensions.size()+1
		var child = get_script().new()
		child.name = NAMES.name_for(index).replace(" ","")
		child.offset = index*8
		child.art = ART[index]
		child.grove = self
		child.setup(town,home)
		child.position = STEP*index
		add_child(child)
		child.set_process(false)
		extensions.append(child)
		var hills: Node = town.get_node("TownLayout/TownScenery/Hills")
		hills.get_node("Skyline06").position.x = -272.+child.position.x
		hills.get_node("Skyline07").position.x = -265.+child.position.x
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -236.+child.position.x


func _markers() -> void:
	if offset:
		grove._markers()
		return
	var combined := markers.duplicate()
	for child in extensions: combined.merge(child.markers)
	town.home_lot.set_street_markers(combined)


func _street(index: int):
	return self if index==0 else extensions[index-1]


func _ready_at(index: int) -> bool:
	if index<0 or index>extensions.size(): return false
	var street = _street(index)
	return street.block!=null and street.dressing==3


func _extension(at: Vector3) -> void:
	# Keep the current block and at most one neighbor on either side.
	# Reserve extra lead time for cars and leave room to reverse.
	var lead := 178. if account.town_vehicle_state().get("self") is Dictionary else 158.
	for i in extensions.size()+1:
		var street = _street(i)
		var distance := absf(at.x-ORIGIN.x-i*STEP.x)
		var retained: bool = street.block!=null or not street.imports.is_empty()
		if i!=current and (absi(i-current)>1 or distance>(194. if retained else lead)):
			if retained: street._retire()
		elif street.known:
			street._stream()
	first_ready = current-1 if _ready_at(current-1) else current
	ready_index = current+1 if _ready_at(current+1) else current
	for i in range(first_ready,ready_index+1):
		if not _ready_at(i): continue
		var street = _street(i)
		var link_ready := _ready_at(i+1)
		# Preserve the old cap until its replacement has solid ground.
		if street.joined!=link_ready: street._lawn(link_ready)
		if i>0:
			street.bend.show()
			street.roads.show()
			street.block.show()
		var near := absf(at.x-ORIGIN.x-i*STEP.x)<149.
		street.block.get_node("Lots").visible = town.mainland!=null or i==current or (near and absf(at.z+12.)<28.)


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
	if yards and lots.size()==ORDER.size(): _refresh_yards()

func _process(_delta: float) -> void:
	if offset or not known or town.indoor: return
	skyline.update(town.get_node("TownLayout"), inside() and not town.changing and town.cedar_enabled(), town.player.global_position.x)
	if town.changing: return
	var at: Vector3 = town.player.global_position
	if account.zone not in ["town","neighborhood"]: return
	if not town.cedar_enabled():
		if not town.mainland and at.x<EDGE: town.player.global_position = Vector3(-75,.05,-12)
		_release()
		var hills: Node = town.get_node("TownLayout/TownScenery/Hills")
		hills.get_node("Skyline06").position.x = -124.
		hills.get_node("Skyline07").position.x = -115.
		hills.get_node("Skyline08").position.z = -84.
		town.get_node("BalloonFestival").cedar_backdrop.show()
		lane.get_node("Board/Name").text = "NEIGHBORHOOD"
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -87.
		_roads(false)
		for child in extensions: child.queue_free()
		extensions.clear()
		known = false
		return
	if town.mainland and not (account.town_vehicle_state().get("self") is Dictionary):
		_land_crossing(at)
		return
	if at.x> -23 or (not inside() and absf(at.z+12)>51):
		if block or not imports.is_empty() or current>0: _release()
		return
	if not block and current==0 and (at.x>=-34 or absf(at.z+12)>=33): return
	_extension(at)
	if not _ready_at(current): return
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
		var next := current
		if absf(at.z+12)<=5.4:
			next = clampi(floori((at.x-EDGE)/STEP.x),first_ready,ready_index)
		if next!=current:
			current = next
			account.cross_block(town)
	account.cross_cedar(town,at.x<EDGE)


# The address frame is narrower than the new countryside. Outside it,
# publish the actual Town pose rather than squeezing it into a yard.
func _land_crossing(at: Vector3) -> void:
	if at.x> -23 or at.x<ORIGIN.x+STEP.x*extensions.size()-194. or absf(at.z+12)>190:
		account.cross_cedar(town,false)
		if block or current or not imports.is_empty(): _release()
		return
	var old := current
	current = clampi(floori((at.x-EDGE)/STEP.x),0,extensions.size())
	_extension(at)
	var local := street_position(at)
	var on_street := at.x<EDGE and _ready_at(current) and absf(local.x)<=66 and absf(local.z)<=30 and at.y>=-.8 and at.y<=12.
	if old!=current and inside() and on_street: account.cross_block(town)
	account.cross_cedar(town,on_street)


func _stream() -> void:
	if not block:
		if not offset and imports.size()<PARK_PARTS.size():
			imports.append(load(PARK_PARTS[imports.size()]))
		elif imports.size()<PARTS.size()+(0 if offset else PARK_PARTS.size()):
			imports.append(load(PARTS[imports.size()-(0 if offset else PARK_PARTS.size())]))
		elif offset and imports.size()==PARTS.size():
			imports.append(load("res://game/town_assets/town-road-art/%s-road-art.glb" % art))
		else:
			_build()
		return
	# A first claim may arrive while this public loop is in use. Keep
	# the floor, park and traffic live. Build one lot per frame, reading
	# the latest committed row even if another sale arrives mid-build.
	if lots.size()<rows.size():
		if not yards: _frontages()
		var slot: int = ORDER[lots.size()]
		var lot: Node3D = pending.pop_front() if not pending.is_empty() else _new_lot(slot)
		_install(slot,lot)
		if lots.size()==ORDER.size():
			_refresh_yards()
			_markers()
	elif dressing<3:
		match dressing:
			0: roads.get_node("Frontages").show()
			1:
				if art=="maple": _maples()
				elif offset: _common()
				else: _plant()
			2:
				if not offset: _play_green()
				elif offset>=32: _landmark()
				imports.clear()
		dressing += 1


func constrain(previous: Vector3, next: Vector3, bounds: Vector2) -> Vector3:
	if previous.x>=EDGE and (absf(next.z+12)>5.4 or not _ready_at(0)):
		next.x = maxf(next.x,EDGE+.01)
	elif previous.x<EDGE:
		var west := ORIGIN.x+STEP.x*ready_index+LAYOUT.END
		if ready_index<extensions.size(): west = EDGE+(ready_index+1)*STEP.x+.01
		next.x = maxf(next.x,west)
		if first_ready>0: next.x = minf(next.x,EDGE+STEP.x*first_ready-.01)
		if absf(next.z+12)>5.4:
			next.x = minf(next.x,EDGE+current*STEP.x-.01)
			if current<ready_index:
				next.x = maxf(next.x,EDGE+(current+1)*STEP.x+.01)
		var x := next.x-ORIGIN.x-STEP.x*current
		var depth := (next.z-ORIGIN.z)*(1 if current%2==1 else -1)
		# Each street opens only at its sign. Guide walkers back toward
		# the spur at the belt of trees instead of through rear gardens.
		if absf(x-SPUR)>6. and depth>13. and depth<SPLIT:
			var before := (previous.z-ORIGIN.z)*(1 if current%2==1 else -1)
			if before<=13.: depth=13.
			elif before>=SPLIT: depth=SPLIT
			else: next.x += clampf(x-SPUR,-6.,6.)-(x-SPUR)
		depth = clampf(depth,-28.-sweep(address_x(x)),LOOP+40.)
		next.z = ORIGIN.z + depth*(1 if current%2==1 else -1)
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
		# Mirror only the visual road. Doors and collision use the survey.
		if (art=="fern")!=(_center()<0.): roads.scale.z = -1.
		bend = roads.get_node("CedarLink")
		bend.position = -STEP
		bend.hide()
		if art=="maple":
			var pond := roads.get_node("DuckPond") as Node3D
			pond.position = POND
			pond.scale = Vector3(1.45,1,1.18)
		roads.get_node("Driveways").hide()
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
		all[slot].owner = null
		street.remove_child(all[slot])
		if rows.is_empty(): all[slot].free()
		else: pending.append(all[slot])
	for part in ["Streets","NorthWalk","SouthWalk","TurnaroundPark/Road","Arrival"]:
		block.get_node(part).hide()
	block.get_node("Ground/Grass").position.y = .005
	add_child(block)
	if town.mainland:
		town.mainland.open_street(roads,art)
		block.get_node("Ground/Grass").hide()
		block.get_node("Ground/Collision").disabled = true
	# Keep the horizon behind the playable ground, including views from the car.
	var lawn := block.get_node("Ground/Grass") as MeshInstance3D
	lawn.scale = Vector3(2,1,4.25)
	# Span both offsets so no sky shows through past the corner lots.
	lawn.position.x = -19.
	if offset:
		# Meet the Cedar lawn without coplanar grass. The ground bodies
		# overlap slightly at the seam so a walker always has support.
		lawn.position.x = -23.2
	_lawn(false)


func _new_lot(slot: int) -> Node3D:
	var lot: Node3D = load(ROOT+"neighborhood_lot.tscn").instantiate()
	lot.set_meta("lot",slot)
	if slot>=4: lot.rotation.y = PI
	return lot


func _frontages() -> void:
	if offset: roads.get_node("Driveways").show()
	yards = load("res://game/progression/yard_visuals.gd").new()
	block.add_child(yards)


func _lawn(extended: bool) -> void:
	joined = extended
	# A street being streamed out is not the end of the route.
	var last: bool = (offset>>3)==(grove.extensions.size() if offset else extensions.size())
	roads.get_node("Turnaround").visible = last
	var lawn := block.get_node("Ground/Grass") as MeshInstance3D
	lawn.scale.x = (134. if offset else 138.)/88. if extended else 2.
	lawn.position.x = (-2.2 if offset else -.2) if extended else (-23.2 if offset else -19.)
	# Hiding the cap also retires its bench collisions. The straight
	# replacement is only exposed once both neighborhoods are ready.
	var island := block.get_node("TurnaroundPark")
	island.visible = last
	for bench in ["GreenBench1","GreenBench2"]:
		island.get_node(bench+"/Solid/Collision").set_deferred("disabled",not last)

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
	_clear_build_site(lot)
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

# Everyone runs this for their own walker, including on a late stream-in.
# The wall shape follows the actual facade and the lot's row rotation.
func _clear_build_site(lot: Node3D) -> void:
	if town.indoor or (account.zone!="neighborhood" and not (town.mainland and account.zone=="town")): return
	if account.town_vehicle_state().get("self") is Dictionary: return
	var wall := lot.get_node("HouseWalls/Shape") as CollisionShape3D
	var half := (wall.shape as BoxShape3D).size*.5
	var at := wall.to_local(town.player.global_position)
	if absf(at.x)>half.x+.5 or absf(at.z)>half.z+.5 or at.y>half.y: return
	var exit: Vector3 = lot.get_node("SafeExit").global_position
	if town.mainland:
		# Only displace an overlapping capsule. Try the closest wall first,
		# rejecting adjacent fences, the mailbox and any other occupied spot.
		var body: CharacterBody3D = town.player
		var outside := Vector2(maxf(0.,absf(at.x)-half.x),maxf(0.,absf(at.z)-half.z))
		for part in body.find_children("*","CollisionShape3D",false,false):
			if not part.disabled and part.shape is CapsuleShape3D:
				if outside.length()>=part.shape.radius: return
				break
		var options := []
		for side in [-1.,1.]:
			options.append(Vector3(side*(half.x+.75),at.y,at.z))
			options.append(Vector3(at.x,at.y,side*(half.z+.75)))
		options.sort_custom(func(a,b): return a.distance_squared_to(at)<b.distance_squared_to(at))
		var space := body.get_world_3d().direct_space_state
		var clearance := PhysicsShapeQueryParameters3D.new()
		clearance.shape = BoxShape3D.new()
		clearance.shape.size = Vector3(1.,1.7,1.)
		clearance.exclude = [body.get_rid()]
		for option in options:
			var point := wall.to_global(option)
			point.y = .08
			clearance.transform = Transform3D(Basis.IDENTITY,point+Vector3.UP*.88)
			if space.intersect_shape(clearance,1).is_empty():
				exit = point
				break
	town.player.global_position = exit
	town.player.velocity = Vector3.ZERO


func _replace(slot: int) -> void:
	var old: Node3D = lots[slot]
	if home.plot==6+offset+slot and home.link.id=="home": home.cancel("The house has changed.")
	var lot := _new_lot(slot)
	lot.transform = old.transform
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
	for child in extensions: child._retire()
	_retire()
	current = 0
	first_ready = 0
	ready_index = 0
	if town.player.trail_boundary==constrain: town.player.trail_boundary = Callable()


func _retire() -> void:
	if not block and imports.is_empty(): return
	dressing = 0
	joined = false
	if offset and roads:
		roads.queue_free()
		roads = null
		bend = null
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
	if current>0: return extensions[current-1].target()
	var id: int = home.plot
	if not lots.has(id-6-offset): return {}
	var anchor: Vector3 = lots[id-6-offset].get_node("Door").global_position
	if not town._near_at(anchor,2.75): return {}
	return {"id":"home","plot":id,"at":anchor,"guest":int(account.saved_home().get("plot",-1))!=id}

func _plant() -> void:
	var pine := load("res://game/trees/ridge-cedar.glb") as PackedScene
	for side in [-1,1]:
		for x in [-34,-25,-18,-12,-5,4,11,18,24,32,38,46,55]:
			if side==1 and absf(street_x(x)-SPUR)<12.: continue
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
		for x in [-31,-22,-13,12,21,33]:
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
	shore.position = Vector3(SPUR,0,_center())
	block.add_child(shore)
	_gate()


func _common() -> void:
	_gate()
	for side in [-1,1]:
		if art=="fern":
			for x in [-16,0]:
				_obstacle(block,Vector3(x,.5,_center()+side*2.),Vector3(8.15,1.,.17))
		else:
			_obstacle(block,Vector3(SPUR,.5,_center()+side*1.12),Vector3(6.15,1.,.17))
			_obstacle(block,Vector3(SPUR,.3,_center()+side*3.5),Vector3(3.5,.6,4.3))
	if art=="birch":
		# The Town walker cannot step up a vertical lip. Ease both ends of
		# the deck into the grass so the crossing works without jumping.
		var deck := StaticBody3D.new()
		var solid := CollisionShape3D.new()
		var shape := ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for x in [-1.,1.]:
			for z in [-1.15,1.15]:
				points.append(Vector3(3.65*x,-.07,z))
				points.append(Vector3(2.8*x,.115,z))
		shape.points = points
		solid.shape = shape
		deck.add_child(solid)
		deck.position = Vector3(SPUR,0,_center())
		block.add_child(deck)


# The common, clear of the crossings at -25 and +9, can reuse Town's
# low-poly scenery without occupying yards or the opposite road reserve.
func _landmark() -> void:
	var park := "park/green_art/"
	match offset>>3:
		4:
			var mill := _feature("firefly/mill",-10.4,-4.55,.61,Vector3(3.1,2.6,1.75))
			var wheel := (load("res://game/firefly/wheel.glb") as PackedScene).instantiate() as Node3D
			mill.add_child(wheel)
			wheel.position.y = 1.92
			var paint := preload("res://game/firefly/trail.gd").paint()
			for mesh: MeshInstance3D in mill.find_children("*","MeshInstance3D",true,false):
				mesh.material_override = paint
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		5:
			for x in [-10.,-6.]: _feature("jetpack/art/ridge-pine",x,3.7,1.1,Vector3(.5,2,.5))
		6: _feature(park+"park-fountain",19.,3.6,.95,Vector3(2.8,1.6,2.8))
		7:
			for x in [-11.,-8.,-5.]: _feature(park+"park-lantern",x,-3.6,.9,Vector3(.38,2.,.38))
		8: _feature(park+"oak-picnic",-14.,3.6,1.,Vector3(2.,.85,1.6))
		9:
			for side in [-1,1]: _feature(park+"park-oak",19.,side*3.7,.8,Vector3(.55,2.,.55))
		10: _feature("activities/playground_art/willow-sandbox",-8.,3.8,.94,Vector3(3.3,.37,3.3))
		11: _feature(park+"park-oak",-18.,-3.5,1.,Vector3(.7,2.,.7))
		12: _feature(park+"park-willow",-14.,-3.8,1.,Vector3(.65,2.,.65))


func _feature(asset: String, x: float, z: float, size: float, hull: Vector3) -> Node3D:
	var model := (load("res://game/"+asset+".glb") as PackedScene).instantiate() as Node3D
	block.add_child(model)
	model.position = Vector3(x,.03,_center()+z)
	model.scale *= size
	_obstacle(block,Vector3(x,hull.y*.5,_center()+z),hull)
	return model


func _gate() -> void:
	var sign := lane.duplicate() as Node3D
	sign.name = "LoopArch"
	for part in ["Junction","RoadOut","RoadBeyond","RoadIntoHills"]:
		sign.get_node(part).free()
	sign.rotation.y = PI if _center()>0 else 0.
	sign.position = Vector3(SPUR,0,signf(_center())*7)
	sign.get_node("LeftPost").position.x = -4.1
	sign.get_node("RightPost").position.x = 4.1
	sign.get_node("Board").scale.x = 1.23
	sign.get_node("Board/Name").text = NAMES.name_for(offset>>3).to_upper()
	var back := sign.get_node("Board/Name").duplicate() as Label3D
	back.rotation.y = PI
	back.position.z *= -1.
	sign.get_node("Board").add_child(back)
	sign.show()
	block.add_child(sign)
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
