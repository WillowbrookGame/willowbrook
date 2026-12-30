extends RefCounted
## O3 in Reef metres. A small continuous safety mesh carries the same height
## field as swimming and the camera, even if all optional sectors are late.
const BOUNDS := preload("res://game/scuba/reef_bounds.gd")
const PARTS := preload("res://game/scuba/reef_mesh.gd")
const JOIN := -64.0
const CELL := 4.0
const TILE := 24
const NORTH := 10
const WEST := -184
const MIN_X := -144.0
const MIN_Z := 28.0
const MAX_Z := BOUNDS.INLET_Z
const DETAIL := Vector3(42,50,58)

static func limit(before: Vector3, at: Vector3) -> Vector3:
	# Only open the part of the west edge bordering this shelf. The
	# separate western arm of the city still belongs to the old bounds.
	if at.x < -BOUNDS.EXTENT.x and before.z >= MIN_Z and before.z <= MAX_Z:
		return Vector3(maxf(MIN_X,at.x),at.y,clampf(at.z,MIN_Z,MAX_Z))
	return BOUNDS.limit(before,at)

static func _sample(x: float, z: float) -> float:
	var d := JOIN-x
	var sand := sin(x*.22+sin(z*.17))*.55+cos(z*.27+x*.08)*.45
	var shelf := smoothstep(27.,34.,d+3.*sin(z*.19))
	return -6.4 - smoothstep(0.,38.,d)*(8.2+sand+1.8*shelf)

static func floor_y(at: Vector3) -> float:
	# Match the two rendered triangles exactly, including their diagonal.
	var x := floorf(at.x/CELL)*CELL
	var z := floorf((at.z-NORTH)/CELL)*CELL+NORTH
	var u := (at.x-x)/CELL
	var v := (at.z-z)/CELL
	var a := _sample(x,z)
	var c := _sample(x+CELL,z+CELL)
	if u>v: return a*(1.-u)+_sample(x+CELL,z)*(u-v)+c*v
	return a*(1.-v)+_sample(x,z+CELL)*(v-u)+c*u

static func _bed() -> ArrayMesh:
	# Same 5.5 cm clearance as the imported sand. Nothing extends under
	# the old floor. No collider or terrain swap at a detail threshold.
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var stride := int((JOIN-WEST)/CELL)+1
	for z in range(NORTH,NORTH+4*TILE+1,int(CELL)):
		for x in range(WEST,int(JOIN)+1,int(CELL)):
			var y := _sample(x,z)
			var i := vertices.size()
			vertices.push_back(Vector3(x,y-.055,z))
			normals.push_back(Vector3.UP)
			var sand := Color("cdb78d").lerp(Color("799a95"),smoothstep(6.4,18.,-y))
			colors.push_back(sand.lightened(.055*(1.+sin(x*42.1+z*37.5))).srgb_to_linear())
			if x>WEST and z>NORTH:
				var a := i-stride-1
				indices.append_array(PackedInt32Array([a,a+1,i,a,i,i-1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_INDEX]=indices
	var bed := ArrayMesh.new()
	bed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return bed

func mount(art: Node3D, cache: Dictionary, field=null) -> void:
	if not field and not cache.has("sand"): cache.sand=_bed()
	var bed := MeshInstance3D.new()
	bed.name="OceanShelf"
	if not field: bed.mesh=cache.sand
	bed.material_override=art._sand
	bed.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	art.add_child(bed)
	for x in range(WEST,int(JOIN),TILE):
		for z in range(NORTH,NORTH+4*TILE,TILE):
			var area := Rect2(x,z,TILE,TILE)
			art.stream.add("Shelf/%d/%d"%[x,z],area,_garden.bind(bed,area,field),"",DETAIL)
	# Reuse the Reef's swimming animation, lifecycle and material. Keep
	# this little shoal local and separate from the mission fish roster.
	var lane: Array[Dictionary]=[]
	for i in 3:
		lane.append({"node":null,"species":"BlueTang","origin":Vector3(-83,-6.2,62),
			"radius":3.6,"rate":.38,"size":.85,"visitor":false,"phase":TAU*i/3.})
	art.stream.add("ShelfFish",Rect2(-87,58,8,8),art._enter_lane.bind(lane),
		art.FISH+"BlueTang.glb",Vector3(28,33,42),art._exit_lane.bind(lane))

func _garden(_asset: Resource, bed: MeshInstance3D, area: Rect2, field=null) -> Node3D:
	# One batch of solid stones per patch. Grass is decorative.
	# Positions are stable across eviction and independent of mission RNG.
	var rng := RandomNumberGenerator.new()
	rng.seed=hash(area.position)
	var cluster := Node3D.new()
	var stone := PARTS.new()
	var grass := PARTS.new()
	var center := area.get_center()+Vector2(rng.randf_range(-5,5),rng.randf_range(-5,5))
	var at := Vector3(center.x,0,center.y)
	at.y=(field.floor_y(at) if field else floor_y(at))-.35
	var size := rng.randf_range(.55,1.35)
	var angle := rng.randf_range(0,TAU)
	var slate := Color("435e78").lerp(Color("527f87"),rng.randf())
	for i in rng.randi_range(3,6):
		var axis := Vector3(cos(angle+i*2.4),0,sin(angle+i*2.4))
		var base := at+axis*i*.88*size
		base.y=(field.floor_y(base) if field else floor_y(base))-.58
		var height := .5+size*(1.95 if i==0 else rng.randf_range(.4,1.15))
		var top := base+axis*.35+Vector3.UP*height
		var r := height*rng.randf_range(.72,1.1)
		stone._stem(base,top,r,r*.57,slate,7)
		stone._stem(top,top+Vector3.UP*.17,r*.57,r*.41,Color("83a5a7"),7)
		for j in 5:
			var root := base+axis*(r+.36)+Vector3(-axis.z,0,axis.x)*(j-2)*.22
			root.y=(field.floor_y(root) if field else floor_y(root))-.18
			var tip := root+Vector3(rng.randf_range(-.54,.54),rng.randf_range(.75,2.25),.19)
			var leaf := Color("36a891") if j%2 else Color("78d2a8")
			var mid := root.lerp(tip,.48)+axis*.19
			grass._tri(root,mid+Vector3.LEFT*.19,tip,leaf)
			grass._tri(root,tip,mid+Vector3.RIGHT*.19,leaf.lightened(.12))
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	for batch in [stone,grass]:
		var item := MeshInstance3D.new()
		item.mesh=batch._mesh()
		item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cluster.add_child(item)
		if batch==stone: shape.shape=item.mesh.create_trimesh_shape()
	solid.add_child(shape)
	cluster.add_child(solid)
	bed.add_child(cluster)
	return cluster
