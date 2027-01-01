extends Node3D
## Native M2 opt-in, attached to SharedWorld. Terrain never participates in
## detail eviction. A missed frame or an aerial approach cannot remove the floor.
const CELL := 64.
const ENTER := 136.
const RETAIN := 186.
var player: CharacterBody3D
var cells := {}
var live := {}
var queue := []
var previous := Vector2.INF
var forward := Vector2.ZERO
var loads := 0
var drops := 0
var peak := 0
var freeze_detail := false
var trees := {}
var proxies := {}
var rock := SphereMesh.new()
var water: MeshInstance3D

func install(town, dir: String) -> void:
	player = town.player
	var field = load(dir+"/mainland.scn").instantiate()
	add_child(field)
	var scenery := town.get_node("TownLayout/TownScenery") as Node3D
	scenery.get_node("Hills").hide()
	var festival = town.get_node("BalloonFestival")
	festival.cedar_backdrop.hide()
	for backdrop in festival.west_backdrops: backdrop.hide()
	# Leave Town's actual bay, ferry and sky alone. The extended water sits
	# below it and only meets the survey floor outside the existing quay.
	water = MeshInstance3D.new()
	water.name = "OuterWater"
	water.mesh = PlaneMesh.new()
	water.mesh.size = Vector2(5400,4400)
	water.position = Vector3(-680,-.163,-415)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(.13,.61,.74,.86)
	mat.roughness = .35
	water.material_override = mat
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	trees[1] = load("res://game/trees/ridge-cedar.glb")
	trees[3] = load("res://game/trees/sun-maple.glb")
	rock.radial_segments = 7
	rock.rings = 3
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("#858b81")
	rock.material = stone
	var rows := FileAccess.get_file_as_bytes(dir+"/groves.bin").to_float32_array()
	for kind in trees: distant(rows,kind)
	var slots := {1:0,2:0,3:0}
	for i in range(0,rows.size(),5):
		var cell := Vector2i(floori(rows[i]/CELL), floori(rows[i+2]/CELL))
		if not cells.has(cell): cells[cell] = []
		var kind := int(rows[i+3])
		var index: int = slots[kind]
		var pose := Transform3D.IDENTITY
		if kind!=2: pose = proxies[kind].get_instance_transform(index)
		cells[cell].append([Vector3(rows[i],rows[i+1],rows[i+2]),kind,rows[i+4],index,pose])
		slots[kind] += 1
	# Limited to the isolated native fixture. The connected bounds are M3.
	player.world_bounds = Vector2(2080,1300)
	town.camera.far = 3300.

func _process(_delta: float) -> void:
	if freeze_detail: return
	var p := Vector2(player.position.x,player.position.z)
	var v := Vector2(player.velocity.x,player.velocity.z)
	var lead := (v*2.).limit_length(42.)
	if p.distance_squared_to(previous)>25 or forward.distance_squared_to(lead)>100:
		previous = p
		forward = lead
		queue.clear()
		var here := Vector2i((p/CELL).floor())
		for x in range(here.x-3,here.x+4):
			for z in range(here.y-3,here.y+4):
				var id := Vector2i(x,z)
				if not cells.has(id) or live.has(id): continue
				var center := (Vector2(id)+Vector2(.5,.5))*CELL
				if minf(center.distance_to(p),center.distance_to(p+lead))<=ENTER:
					queue.append([center.distance_to(p+lead*.5),id])
		queue.sort_custom(func(a,b): return a[0]<b[0])
	if not queue.is_empty():
		_plant(queue.pop_front()[1])
	# Retire only after the nearest replacement cell is in the tree.
	for id in live.keys():
		if ((Vector2(id)+Vector2(.5,.5))*CELL).distance_to(p)>RETAIN:
			for row in cells[id]:
				if row[1]!=2: proxies[row[1]].set_instance_transform(row[3],row[4])
			live[id].queue_free()
			live.erase(id)
			drops += 1

func _plant(id: Vector2i) -> void:
	var batch := StaticBody3D.new()
	var rocks := []
	for row in cells[id]:
		var pos: Vector3 = row[0]
		var k: float = row[2]
		var solid := CollisionShape3D.new()
		if row[1]!=2:
			proxies[row[1]].set_instance_transform(row[3],Transform3D(Basis.IDENTITY,Vector3(0,-300,0)))
			var tree := trees[row[1]].instantiate() as Node3D
			tree.position = pos-Vector3.UP*.13
			tree.scale *= 8.*k
			tree.rotation.y = pos.x
			batch.add_child(tree)
			var stem := CylinderShape3D.new()
			stem.radius = .32*k
			stem.height = 4.8*k
			solid.shape = stem
			solid.position = pos+Vector3.UP*(stem.height*.5-.16)
		else:
			var lump := Vector3(1.8,.88,1.32)*k
			rocks.append(Transform3D(Basis.from_scale(lump),pos))
			var stone := SphereShape3D.new()
			stone.radius = .77*k
			solid.position = pos-Vector3.UP*.32*k
			solid.shape = stone
		batch.add_child(solid)
	if not rocks.is_empty():
		var group := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rock
		mm.instance_count = rocks.size()
		for j in rocks.size(): mm.set_instance_transform(j,rocks[j])
		group.multimesh = mm
		batch.add_child(group)
	add_child(batch)
	live[id] = batch
	loads += 1
	peak = maxi(peak,live.size())

# A cheap distant crown stays visible until its corresponding cell is ready.
func distant(rows: PackedFloat32Array, kind: int) -> void:
	var crowns := MultiMeshInstance3D.new()
	crowns.name = "Grove%d"%kind
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var model = load("res://game/snowbell/shapes.gd").new()
	model.cone(Vector3.DOWN*.2,4.9,.35,.19,Color("#785438"),4)
	if kind==1:
		model.cone(Vector3.UP*1.6,4.4,1.94,0.,Color("#376a57"),5)
		model.cone(Vector3.UP*4.,4.1,1.39,0.,Color("#53836a"),5)
	else:
		model.cone(Vector3.UP*2.7,2.3,1.,2.7,Color("#799550"),5)
		model.cone(Vector3.UP*5.,2.9,2.7,.63,Color("#a3bc62"),5)
	mm.mesh = model.mesh()
	var indices := []
	for i in range(0,rows.size(),5):
		if int(rows[i+3])==kind: indices.append(i)
	mm.instance_count = indices.size()
	for slot in indices.size():
		var i: int = indices[slot]
		var k := rows[i+4]
		var center := Vector3(rows[i],rows[i+1],rows[i+2])
		mm.set_instance_transform(slot,Transform3D(Basis.from_scale(Vector3.ONE*k),center))
		var color := Color.WHITE
		mm.set_instance_color(slot,color.darkened(.09+.08*sin(rows[i])))
	crowns.multimesh = mm
	crowns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(crowns)
	proxies[kind] = mm
