extends Node3D
## The west edge of Town meets block 0. Keep door and driveway markers local.
const ORIGIN := Vector3(-120,0,-12)
const EDGE := -79.2
const MAPLE_OFFSET := Vector3(-82,0,0)
const BEND := EDGE - 82.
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
	pos.z = address_z(pos.x, pos.z, current==1)
	return pos


# Survey used by build_town_road_art.py and cedar_lane.mjs. The gate and
# turnaround stay fixed. Stretch the inner verge into a little public park.
static func sweep(x: float) -> float:
	return 11.4*smoothstep(0.,1.,1.-absf(x-4.8)/31.8)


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
		hills.get_node("Skyline06").position.x = -286.
		hills.get_node("Skyline07").position.x = -277.
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -249.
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
	if at.x > -87.:
		if maple.block or not maple.imports.is_empty():
			maple._release()
			last_visible = -1
			_lawn(false)
			roads.get_node("Turnaround").show()
		return
	if at.x < -100. or maple.block:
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
		hills.get_node("Skyline06").position.x = -204.
		hills.get_node("Skyline07").position.x = -195.
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -167.
	known = true
	if not offset: lane.get_node("Board/Name").text = "CEDAR GROVE"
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
		for trees in town.get_node("BalloonFestival").west_backdrops: trees.position.x = -87.
		_roads(false)
		if maple:
			maple.queue_free()
			maple = null
		known = false
		return
	if at.x> -23 or absf(at.z+12)>51:
		if block or not imports.is_empty(): _release()
		return
	if block or (at.x < -34 and absf(at.z+12)<33): _stream()
	if not block: return
	_extension(at)
	if maple_ready():
		# Keep both sides near the bend. Distant lots do not submit meshes.
		var section := 0 if at.x> -105. else (2 if at.x< -215. else 1)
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
		if imports.size()<PARTS.size():
			imports.append(load(PARTS[imports.size()]))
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
			next.x = maxf(next.x,ORIGIN.x+MAPLE_OFFSET.x-42.)
			if absf(next.z+12)>5.4:
				if current==0:
					next.x = maxf(next.x,minf(previous.x,BEND+.01))
				else:
					next.x = minf(next.x,BEND-.01)
		else:
			next.x = maxf(next.x,ORIGIN.x-42.)
		var x := next.x-ORIGIN.x-(MAPLE_OFFSET.x if current==1 else 0.)
		next.z = ORIGIN.z + clampf(next.z-ORIGIN.z,street_z(x,-28.,current==1),street_z(x,28.,current==1))
		if absf(next.z+12)>5.4: next.x = minf(next.x,EDGE-.01)
	next.z = clampf(next.z,-bounds.y,bounds.y)
	return next

func _build() -> void:
	var scene := imports[PARTS.size()-1] as PackedScene
	block = scene.instantiate()
	if offset:
		block.hide()
		roads = (imports.back() as PackedScene).instantiate()
		ROAD_ART.apply_palette(roads)
		bend = roads.get_node("CedarBend")
		bend.position = -MAPLE_OFFSET
		bend.hide()
		var pond := roads.get_node("DuckPond") as Node3D
		pond.position = POND
		pond.scale = Vector3(.64,1,.64)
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
	ground.size.z = 84.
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
	lawn.scale = Vector3(1.44,1,1.55)
	lawn.position.x = -19.
	if offset:
		# Meet the Cedar lawn without coplanar grass. The ground bodies
		# overlap slightly at the seam so a walker always has support.
		lawn.position.x = -22.56
		block.get_node("Arrival").hide()


func _lawn(extended: bool) -> void:
	var lawn := block.get_node("Ground/Grass") as MeshInstance3D
	lawn.scale.x = 1.0 if extended else 1.44
	lawn.position.x = 1.44 if extended else -19.

func _install(slot: int, lot: Node3D) -> void:
	block.get_node("Lots").add_child(lot)
	# Replacements already inherit a bent transform. Derive depth from the
	# immutable slot again so upgrades never move a house twice.
	var side := -1. if slot<4 else 1.
	var x := lot.position.x
	lot.position.z = street_z(x,side*16.,offset!=0)
	# Keep the parking markers at their actual positions for local queries.
	var pad := block.get_node("Driveways").get_child(slot) as Node3D
	pad.position.z = street_z(pad.position.x,side*10.6,offset!=0)
	var path := lot.get_node("FrontPath") as MeshInstance3D
	var reach := absf(lot.position.z-street_z(x,side*6.,offset!=0))+.55
	path.scale.z = (reach-3.6)/5.6
	path.position.z = (reach+3.6)*.5
	for part in ["Mailbox","MailboxArt"]:
		var box := lot.get_node(part) as Node3D
		box.position.z = absf(lot.position.z-street_z(x-side*2.2,side*8.6,offset!=0))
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
	for i in 26:
		var tree := pine.instantiate() as Node3D
		block.add_child(tree)
		var x := -40+i%13*6.6
		tree.position = Vector3(x,0,street_z(x,(-1 if i<13 else 1)*(25+i%3),false))
		tree.scale *= 8.25+1.27*(i%4)
	for i in (0 if maple_enabled else 7):
		var tree := pine.instantiate() as Node3D
		block.add_child(tree)
		tree.position = Vector3(-42+i%2*2,0,(-1 if i%2 else 1)*(10+i*2))
		tree.scale *= 7.6+1.45*(i%3)

	for side in [-1,1]:
		for x in [-18,0,18,37]:
			var tree := pine.instantiate() as Node3D
			block.add_child(tree)
			tree.position = Vector3(x,0,street_z(x,side*(16 if x!=37 else 8),false))
			tree.scale *= 5.8+.43*side


const POND := Vector3(4.2,0,-2.55)

func _maples() -> void:
	var shore := StaticBody3D.new()
	var bank := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.28
	shape.height = 1.8
	bank.shape = shape
	shore.add_child(bank)
	shore.position = POND
	block.add_child(shore)
	var sign := lane.duplicate() as Node3D
	sign.name = "MapleArch"
	for part in ["Junction","RoadOut","RoadBeyond","RoadIntoHills"]:
		sign.get_node(part).free()
	sign.position = Vector3(37,0,0)
	sign.get_node("Board/Name").text = "MAPLE HOLLOW"
	sign.get_node("Board/Name").double_sided = true
	sign.show()
	block.add_child(sign)


func _play_green() -> void:
	# Small chalk hopscotch court inside the sweeping bend, away from driveways.
	var green := Node3D.new()
	green.name = "Hopscotch"
	block.add_child(green)
	green.position = Vector3(1.44,.01,2.55)
	green.rotation.y = -PI/2
	var tree := (load("res://game/trees/ridge-cedar.glb") as PackedScene).instantiate() as Node3D
	block.add_child(tree)
	tree.position = Vector3(1.65,0,4.35)
	tree.scale *= 6.2
	var palette := ["f9bd57","6ecac2","f68472","85a4e6"]
	var n := 0
	for row in 7:
		for offset in ([-.45,.45] if row%2 else [0.]):
			var step := Node3D.new()
			green.add_child(step)
			step.position = Vector3(offset,0,-.92*row)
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
