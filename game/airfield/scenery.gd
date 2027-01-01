extends Node3D
## Distant scenery shares one draw per kind. The runway, outposts, drops and
## interactive props are separate, editable objects in airfield.tscn.
const FIR := preload("res://game/airfield/fir.glb")
const CHERRY := preload("res://game/airfield/cherry.glb")
const SPRUCE := preload("res://game/airfield/spruce.glb")
const FLOWERS := preload("res://game/airfield/daisies.glb")
const CLOUD := preload("res://game/airfield/cloud.glb")
const BALLOON := preload("res://game/airfield/balloon.glb")
const SAIL := preload("res://game/airfield/sail.glb")
const FENCE := preload("res://game/airfield/fence.glb")
const ISLE := preload("res://game/airfield/isle_1.glb")
const RIPPLES := preload("res://game/airfield/ripples.glb")
const ROCKS := preload("res://game/airfield/rocks.glb")
const PEAKS := preload("res://game/airfield/peaks.glb")
const WATER := preload("res://game/airfield/water.gdshader")
const BALLOON_BOB := 1.25
var _balloon_height: float
var _placements := {}
var _rng := RandomNumberGenerator.new()
var _clock := 0.0
var _waves := RIPPLES.instantiate()
var field: Node3D


func build(world: Node3D) -> void:
	field = world
	_balloon_height = field.get_node("BigBalloon").position.y
	_rng.seed = 78021
	var ocean := MeshInstance3D.new()
	ocean.mesh = PlaneMesh.new()
	ocean.mesh.size = Vector2(1040,1040)
	ocean.mesh.subdivide_width = 78
	ocean.mesh.subdivide_depth = 78
	ocean.material_override = ShaderMaterial.new()
	ocean.material_override.shader = WATER
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.position.y = -3
	add_child(ocean)
	add_child(_waves)
	_waves.position.y = -2.94
	if field.get("host_town"):
		_floor_patch(Vector3(-17.2,.016,26.5),Vector2(10.8,4.5),"ffda9b")
	_floor_patch(Vector3(-12,.014,18), Vector2(13.6,14.6), "efbd7c")
	_floor_patch(Vector3(-11,.018,29), Vector2(4.4,7.4), "ffda9b")
	_floor_patch(Vector3(12,.018,18), Vector2(13,7.5), "f2ca86")
	_floor_patch(Vector3(0,.009,20), Vector2(30,4.1), "fdde9f")
	for i in range(32):
		var a := TAU*i/32.0
		_scatter(CLOUD, Vector3(291*cos(a),_rng.randf_range(27,68),291*sin(a)),_rng.randf_range(2,5))
		if i % 3 == 0:
			_boat(Vector3(202*cos(a),-3,202*sin(a)),1.9,a)
		if i % 4 == 0:
			var point := Vector3(260*cos(a),0,260*sin(a))
			_scatter(ISLE,point,1,0,Vector3(32,1,26))
			_scatter(PEAKS,point,1.42,a)
			_grove(point, i%3, 6)
	for i in range(10):
		var point := Vector3(124,0,0).rotated(Vector3.UP,TAU*i/10.0+.14)
		_boat(point+Vector3(14,-3,7),1.3,i)
		if i in [0, 3, 5, 7, 9]:
			_scatter(BALLOON,point+Vector3(0,48+i,0),1.4)
		_scatter(CLOUD,point+Vector3(-29,50+(i%3)*7,-9),1.65)
	for i in 3:
		var island: Node3D = field.get_node("Islands").get_child(i)
		_grove(island.position,i,19,island)
		for j in 6:
			var a := TAU*j/6.0
			_scatter(ROCKS,island.position+Vector3(32*cos(a),-2.66,27*sin(a)),.84,a)
		for j in 9:
			var garden := island.transform * Vector3(8+j%3*2,.03,floorf(j/3.0)*2)
			_scatter(FLOWERS,garden,2.0)
	# Airborne activities keep their own islands. Ground walkers only see
	# the apron and the mainland around it.
	var linked: bool = field.get("host_town")!=null and field.host_town.get("mainland")!=null
	if linked:
		var backdrop := Node3D.new()
		backdrop.name = "FlightBackdrop"
		field.add_child(backdrop)
		ocean.reparent(backdrop,false)
		_waves.reparent(backdrop,false)
		_flush(backdrop)
		field.show_flight_backdrop(false)
	for side in [-1,1]:
		for j in 24:
			if linked and j in [11,12]: continue
			var z := (j-11.5)*3.4
			_scatter(FENCE,Vector3(side*30.7,0,z),1,PI*.5)
			_scatter(FIR,Vector3(side*_rng.randf_range(33,37),0,z),_rng.randf_range(.93,1.76))
			if j % 2 == 0:
				_scatter(CHERRY,Vector3(side*32,0,z+1.2),_rng.randf_range(1,1.68))
			if j % 3 == 0:
				_scatter(FLOWERS,Vector3(side*27.8,0,z),1.13)
		for j in range(-8,9):
			if field.get("host_town") and side==1 and j in [-4,-3]: continue
			if linked and abs(j)<=1: continue
			_scatter(FENCE,Vector3(j*3.42,0,side*44.5),1)
			if abs(j)>2 and not (field.get("host_town") and side==1 and j==-2):
				_scatter(FIR,Vector3(j*3.8,0,side*48),_rng.randf_range(.93,1.5))
		for j in 17:
			_scatter(FLOWERS,Vector3(side*_rng.randf_range(7,24),.01,_rng.randf_range(-35,-9)),1.15)
	for point in [Vector3(-20,0,26),Vector3(-7,0,30),Vector3(-21,0,15),Vector3(-18,0,30),Vector3(9,0,15),Vector3(16,0,15)]:
		_scatter(FLOWERS,point,1.14)
	for point: Vector3 in [Vector3(-24,0,26),Vector3(-21,0,-2),Vector3(20,0,26),Vector3(22,0,6),Vector3(15,0,-18)]:
		if field.get("host_town") and point.x==-24: point.x = -27
		# Leave a clear camera arm through the mainland's west opening.
		if linked and point.x==-21: point.z = -10
		_scatter(CHERRY,point,1.45)
		var trunk := StaticBody3D.new()
		add_child(trunk)
		trunk.position = point + Vector3.UP*1.22
		var shape := CollisionShape3D.new()
		shape.shape = CylinderShape3D.new()
		shape.shape.radius = .34
		shape.shape.height = 2.44
		trunk.add_child(shape)
	_flush(self)
	if linked:
		_install_fences()


func _flush(parent: Node3D) -> void:
	for scene: PackedScene in _placements:
		var source := scene.instantiate()
		var mesh: MeshInstance3D = source.find_children("*","MeshInstance3D",true,false)[0]
		var batch := MultiMeshInstance3D.new()
		batch.name = scene.resource_path.get_file().get_basename()
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh.mesh
		mm.instance_count = _placements[scene].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i,_placements[scene][i])
		batch.multimesh = mm
		parent.add_child(batch)
		source.free()
	_placements.clear()


func _install_fences() -> void:
	var rails := StaticBody3D.new()
	add_child(rails)
	for pose in _fence_posts:
		var fence := CollisionShape3D.new()
		fence.shape = BoxShape3D.new()
		fence.shape.size = Vector3(3.39,1.12,.16)
		fence.transform = pose.translated(Vector3.UP*.56)
		rails.add_child(fence)

var _fence_posts: Array[Transform3D] = []

# Airfield is now north of Town. The old ocean rings overlap the Green
# while the field is resident, leaving sails above the ground at y = 0.
func _boat(point: Vector3, size: float, yaw: float) -> void:
	if field.get("host_town"):
		var at := to_global(point)
		var bounds := preload("res://game/town_routes.gd").WORLD_BOUNDS + Vector2(6,6)
		if absf(at.x) < bounds.x and absf(at.z) < bounds.y: return
	_scatter(SAIL,point,size,yaw)


func _scatter(scene: PackedScene, point: Vector3, size: float, yaw := 0.0, stretch := Vector3.ONE) -> void:
	if not _placements.has(scene):
		_placements[scene] = []
	var pose := Transform3D(Basis(Vector3.UP,yaw).scaled(stretch*size),point)
	_placements[scene].append(pose)
	if scene==FENCE: _fence_posts.append(pose)


func _grove(center: Vector3, kind: int, count: int, island: Node3D = null) -> void:
	for i in count:
		var angle := i*TAU/count
		var pos := center + Vector3(cos(angle)*_rng.randf_range(15,25),0,sin(angle)*_rng.randf_range(15,21))
		if island:
			var local := island.transform.affine_inverse() * pos
			if local.z > 5 and absf(local.x)<12: continue
		_scatter([FIR,CHERRY,SPRUCE][kind],pos,_rng.randf_range(.95,1.84))


func _floor_patch(at: Vector3, size: Vector2, ink: String) -> void:
	var patch := MeshInstance3D.new()
	patch.mesh = PlaneMesh.new()
	patch.mesh.size = size
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = Color(ink)
	paint.roughness = 1.0
	patch.material_override = paint
	add_child(patch)
	patch.position = at


func _process(delta: float) -> void:
	_clock += delta
	_waves.position.x = sin(_clock*.58)*.82
	field.get_node("Field/Windsock/Sleeve").rotation = Vector3(0,.18*sin(_clock*1.8),-.21+.12*sin(_clock*3.2))
	field.get_node("Islands/Blossom/Landmark/Sails").rotation.z -= delta*.58
	field.get_node("BigBalloon").position.y = _balloon_height+sin(_clock*.69)*BALLOON_BOB
	field.get_node("Ferry").rotation.z = .1*sin(_clock*1.6)
