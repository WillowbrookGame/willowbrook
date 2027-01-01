extends "res://game/firefly/forest.gd"
## The authoritative map stays in Woods coordinates. Only scenery is paged.
const L := preload("res://game/firefly/valley_layout.gd")
const RIBBON := preload("res://game/firefly/river_bend.gdshader")
const ENTER := 46.
const RETAIN := 55.
const SIGHTS := {
	"mill":Vector2(4,0), "bridge":Vector2(-3,0), "camp":Vector2(-19,11),
	"treehouse":Vector2(38,-30), "grotto":Vector2(-54,-16), "willow":Vector2(-6,-44),
	"landing":Vector2(47,22), "summit":Vector2(57,-43), "circle":Vector2(-49,32)}
const SIGNS := [
	[5,55,"Bug Net","Ember Camp",-1],[-6,38,"Mill Bridge","Camp",-1],
	[5,31,"Firefly Meadow","Wildwater",1],[-6,19,"Ember Camp","Crystal Falls",-1],
	[2,10,"Mill","Rafting",1],[-7,-10,"Pink Willow","Crystal Falls",-1],
	[10,-15,"Treehouse","Sunrise Ridge",1],[21,10,"Wildwater","River Bend",1],
	[-29,10,"Lantern Ring","Crystal Falls",-1],[33,19,"Wildwater","Landing",1],[43,23,"Sanctuary","Nature trail",1]]
var tiles := {}
var sights := {}
var village
var loads := 0
var drops := 0
var peak := 0
var steps := {}
var _painted := TRAIL.paint()
var _flash := QuadMesh.new()
var _tasks := {}
var _ready_draws := []
var _last := Vector2.INF
var _to_load := []
var _to_drop := []
var _nearby := []
var _signs := {}
var _pending_job := ""

func prepare(env: Environment, sun: DirectionalLight3D) -> void:
	_unpack(env,sun)
	_env.fog_density=.046
	glow.shader = GLOW
	glow.set_shader_parameter("wheel",to_global(Vector3(4.,6.47,-1.2)))
	glow.set_shader_parameter("across",global_basis.x)
	water.shader = RIBBON

var open_banks := false
var installed := 0

# The perimeter used to face an inaccessible backdrop. Keep the spring
# cliffs and real trees. Drop the large decorative wall and its false trunks.
func _open_edge(id: String, transforms: PackedFloat32Array) -> PackedFloat32Array:
	if id!="Rock" and not id.begins_with("Fir"): return transforms
	var visible := PackedFloat32Array()
	for i in range(0,transforms.size(),12):
		var x := transforms[i+3]
		var z := transforms[i+11]
		var rim := absf(x)>67. or z< -53. or (z>61. and absf(x)>11.)
		var spring := x< -54. and absf(z+16.)<9.
		if rim and not spring:
			if id=="Rock" and transforms[i+5]>2.: continue
			if id.begins_with("Fir") and (absf(x)>67. or z< -53.): continue
		visible.append_array(transforms.slice(i,i+12))
	return visible

func install_floor() -> bool:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var row := L.GRID.y-1-installed
	shape.shape = load(L.ROOT+"basin%d.res"%row)
	shape.position = Vector3(0,0,L.ORIGIN.y+(row+.5)*L.TILE)
	body.add_child(shape)
	add_child(body)
	installed+=1
	return installed==L.GRID.y

func _ground_tile(key: Vector2i) -> void:
	var ground := MeshInstance3D.new()
	var data := load(L.tile_name(key)) as ArrayMesh
	ground.mesh = data
	ground.material_override = _painted
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.name = "Glade%d_%d"%[key.x,key.y]
	add_child(ground)
	for id in data.get_meta_list():
		if id=="trunks":
			for p in data.get_meta(id):
				TRAIL.solid(ground,Vector3(p.x,3,p.z),Vector3(.78*p.y,12,.78*p.y))
			continue
		var transforms = data.get_meta(id)
		if not transforms is PackedFloat32Array: continue
		if open_banks: transforms = _open_edge(id,transforms)
		if transforms.is_empty(): continue
		var source := MultiMesh.new()
		source.transform_format=MultiMesh.TRANSFORM_3D
		source.use_custom_data=id=="fly"
		source.use_colors=id=="fly"
		source.instance_count=int(transforms.size()/(20 if id=="fly" else 12))
		source.buffer=transforms
		var batch := MultiMeshInstance3D.new()
		batch.multimesh=source
		batch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if id=="fly":
			source.mesh=_flash
			batch.material_override=glow
			batch.extra_cull_margin=3
		else:
			source.mesh=meshes[id]
			if id in ["Brush2","Cap1","Gravel","Pad"]: batch.visibility_range_end=20
		ground.add_child(batch)
	tiles[key]=ground
	loads+=1
	peak=maxi(peak,tiles.size())

func _plan(at: Vector2) -> void:
	_last=at
	_to_load.clear()
	_to_drop.clear()
	_nearby.clear()
	var distance := {}
	for j in L.GRID.y:
		for i in L.GRID.x:
			var key := Vector2i(i,j)
			var corner := Vector2(L.ORIGIN+key*L.TILE)
			var d := at.distance_to(at.clamp(corner,corner+Vector2.ONE*L.TILE))
			if not tiles.has(key) and d<ENTER:
				_to_load.append(key)
				distance[key]=d
			elif tiles.has(key) and d>RETAIN:
				_to_drop.append(key)
	_to_load.sort_custom(func(a,b): return distance[a]<distance[b])
	for id in SIGHTS:
		var d := at.distance_to(SIGHTS[id])
		if not sights.has(id) and d<ENTER:
			_nearby.append(id)
		elif sights.has(id) and d>RETAIN:
			if id=="landing": village=null
			sights[id].queue_free()
			sights.erase(id)
	_nearby.sort_custom(func(a,b): return at.distance_squared_to(SIGHTS[a])<at.distance_squared_to(SIGHTS[b]))
	for index in SIGNS.size():
		var signpost: Array=SIGNS[index]
		var d := at.distance_to(Vector2(signpost[0],signpost[1]))
		if d<29 and not _signs.has(index): _nearby.append(index)
		elif d>37 and _signs.has(index):
			_signs[index].queue_free()
			_signs.erase(index)

func stream(at: Vector3,depth: float) -> void:
	var p := _xz(at)
	if p.distance_squared_to(_last)>1.: _plan(p)
	var start := Time.get_ticks_usec()
	_pending_job=""
	_step(p,depth)
	if not _pending_job.is_empty():
		steps[_pending_job]=maxi(steps.get(_pending_job,0),Time.get_ticks_usec()-start)

func prime(at: Vector3) -> void:
	_plan(_xz(at))
	for i in 80:
		_pending_job=""
		_step(_xz(at),96.)
		if _pending_job.is_empty(): break


func _step(p: Vector2,depth: float) -> void:
	if not _to_load.is_empty():
		_pending_job="glade"
		_ground_tile(_to_load.pop_front())
		return
	if not _to_drop.is_empty():
		_pending_job="release"
		var key: Vector2i=_to_drop.pop_back()
		tiles[key].queue_free()
		tiles.erase(key)
		drops+=1
		return
	# Each job runs once per crossing. Keep stateful controllers when walking
	# away from a clearing so inventory, multiplayer and songs stay in sync.
	var host := get_parent()
	if depth>3 and not _tasks.has("hunt"):
		_once("hunt")
		host.finish_stream()
		return
	if depth>6 and not _tasks.has("wildlife"):
		_once("wildlife")
		_wildlife()
		return
	if depth>10 and not _tasks.has("camp"):
		_once("camp")
		host._setup_camp()
		for item in host.camp.view.find_children("*","GeometryInstance3D",true,false):
			item.visibility_range_end=27.
		return
	if depth>14 and not _tasks.has("banks"):
		_once("banks")
		_banks()
		TRAIL.camp_collision($Camp)
		TRAIL.solid($WishingTree,Vector3(0,3,0),Vector3(2,6,2))
		return
	if depth>18 and not _tasks.has("ridge"):
		_once("ridge")
		_ridge()
		return
	if p.y<50 and not _tasks.has("river"):
		_once("river")
		_river()
		return
	if depth>26 and not _tasks.has("swarm"):
		_once("swarm")
		_swarm()
		return
	if not _ready_draws.is_empty():
		_pending_job="first draw"
		var item = _ready_draws.pop_front()
		if is_instance_valid(item): item.layers=1
		return
	if p.y<69 and not _tasks.has("lanterns"):
		_once("lanterns")
		_lantern_walk()
		return
	if not _nearby.is_empty():
		var id = _nearby.pop_front()
		if id is int:
			_pending_job="guide"
			_signpost(id)
		else:
			_pending_job=id
			_sight(id)
		return
	if not _tasks.has("fire") and p.distance_to(SIGHTS.camp)<33:
		_once("fire")
		var before := get_child_count()
		_hearth($Camp.position+Vector3(0,.82,2))
		for i in range(before,get_child_count()):
			var root := get_child(i)
			var items := root.find_children("*","GeometryInstance3D",true,false)
			if root is GeometryInstance3D: items.append(root)
			for item in items:
				item.visibility_range_end=32
				item.layers=0
				_ready_draws.append(item)
		return
	if village: _pending_job=village.stream(p)

func _once(id: String) -> void:
	_pending_job=id
	_tasks[id]=true

func _sight(id: String) -> void:
	if id=="landing":
		village=load("res://game/firefly/village.gd").new()
		sights[id]=village
		add_child(village)
		return
	var holder := Node3D.new()
	sights[id]=holder
	match id:
		"summit","circle":
			add_child(holder)
			_sanctuary(holder,id=="summit")
			return
	var anchor: Node3D = {"mill":$Mill,"bridge":$Bridge,"grotto":$Falls,"willow":$WishingTree,"camp":$Camp,"treehouse":$Treehouse}[id]
	anchor.add_child(holder)
	var scene := load("res://game/firefly/"+id+".glb") as PackedScene
	holder.add_child(scene.instantiate())
	if id=="mill":
		var wheel := (load("res://game/firefly/wheel.glb") as PackedScene).instantiate()
		$Mill/Wheel.add_child(wheel)
		holder.tree_exiting.connect(wheel.queue_free)
		_paint(wheel)
	_paint(holder)
	if id=="camp" and _tasks.has("fire"):
		var mat := ShaderMaterial.new()
		mat.shader=preload("res://game/firefly/firelight.gdshader")
		mat.set_shader_parameter("pit",to_global($Camp.position+Vector3(0,.82,2)))
		for mesh in holder.find_children("*","MeshInstance3D",true,false): mesh.material_override=mat

func _paint(root: Node) -> void:
	for mesh in root.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=_painted
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _river() -> void:
	# Bank-to-bank strips follow the exact same curve as the walkable basin.
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	var run := 0.
	var last := Vector2(-57,-16)
	for i in 259:
		var x := -57.+.5*i
		var p := Vector2(x,L.channel(x))
		run+=p.distance_to(last)
		last=p
		for j in range(-4,5):
			var index := v.size()
			v.append(Vector3(x,-.32,p.y+j*L.width(x)))
			uv.append(Vector2(run,j))
			if i and j> -4: indices.append_array([index-10,index-1,index,index-10,index,index-9])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var river := MeshInstance3D.new()
	river.mesh=mesh
	river.material_override=water
	river.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(river)
	var spray := ShaderMaterial.new()
	spray.shader=RIBBON
	spray.set_shader_parameter("cascade",true)
	_falls=_plane($Falls.position+Vector3(3,3.05,0),Vector2(7,6),spray)
	_falls.rotation.z=PI*.5
	for i in 3:
		_foam.append(piece("Foam",$Falls.position+Vector3(3.24,-.25,-3+i*2.1)))
	for i in range(-3,4):
		piece("Rock",Vector3(24+.38*sin(1.5*i),-.59,i*1.08)).scale=Vector3.ONE*.78

func _swarm() -> void:
	for i in 28:
		var a := TAU*i/28
		_spark($WishingTree.position+Vector3(5.7*cos(a),rng.randf_range(2.6,7),5.7*sin(a)),2.5,Color("ff98b8"),.45)
	for i in 90:
		var at := Vector3(rng.randf_range(-8,9),rng.randf_range(.66,4.2),rng.randf_range(-5,22))
		_spark(at,.75,Color("ffef71") if i%3 else Color("59ffdf"),rng.randf_range(.41,1.22),i/90.0)
	_flush()

func _lantern_walk() -> void:
	# Three sagging garlands mark the clearing on the way out and guide
	# the player home. The lanterns use the existing painted wish mesh.
	for spec in [[0,58],[-6,48],[1,36]]:
		var centre := Vector3(spec[0],0,spec[1])
		for side in [-1,1]:
			ZONE.box(self,"Pine",centre+Vector3(side*3.85,2.32,0),Vector3(.15,4.64,.15),Color("955539"))
		for j in range(-4,5):
			var p:=centre+Vector3(j*.96,3.53+.058*j*j,0)
			var lamp:=piece("Wish",p-Vector3.UP*.22)
			lamp.scale=Vector3.ONE*.56
			if j==4: continue
			var delta:=Vector3(.96,.058*(2*j+1),0)
			ZONE.box(self,"Cord",p+delta*.5,Vector3(delta.length(),.032,.032),Color("624342"))
			get_child(-1).rotation.z=atan2(delta.y,delta.x)

func _signpost(index: int) -> void:
	var spec: Array=SIGNS[index]
	var post := Node3D.new()
	add_child(post)
	_signs[index]=post
	post.position=Vector3(spec[0],0,spec[1])
	ZONE.box(post,"Cedar",Vector3.UP*1.17,Vector3(.16,2.34,.16),Color("774039"))
	var lamp := piece("Wish",Vector3.UP*2.52,post)
	lamp.scale=Vector3.ONE*.48
	for i in 2:
		var h := 1.97-.52*i
		ZONE.box(post,"Guide",Vector3.UP*h,Vector3(3.43,.49,.21),Color("245052") if i==0 else Color("684059"))
		for side in [-1,1]:
			var text: String=spec[2+i]
			text = text+"  >" if spec[4]*side>0 else "<  "+text
			var label := TRAIL.sign_at(post,Vector3(0,h,.116*side),text,.0057)
			label.rotation.y=PI if side<0 else 0.
			label.visibility_range_end=17

func _sanctuary(root: Node3D, summit: bool) -> void:
	# A lantern circle in the high meadow and a sunrise balcony at the ridge.
	root.position=Vector3(57,7,-46) if summit else Vector3(-49,4,32)
	var count := 9 if summit else 14
	for i in count:
		var a := lerpf(-1.48,1.48,float(i)/(count-1)) if summit else TAU*i/count
		var p := Vector3(sin(a),0,-cos(a))*4.5
		var stone := piece("Rock",p-Vector3.UP*.39,root)
		stone.scale=Vector3(.87,1.04+.35*cos(4*a),.82)
		var light := piece("Wish",p+Vector3.UP*(2.02+.45*cos(a*4)),root)
		light.scale=Vector3.ONE*.72
		var sparkle := piece("Star",p+Vector3.UP*(2.95+.45*cos(a*4)),root)
		sparkle.scale=Vector3.ONE*.33
		sparkle.rotation.y=-a
	if summit:
		ZONE.box(root,"Lookout",Vector3(0,-.14,0),Vector3(7,.3,6),Color("995748"))
		TRAIL.solid(root,Vector3(0,-.14,0),Vector3(7,.3,6))
		ZONE.box(root,"Rail",Vector3(0,1,-2.75),Vector3(7,.16,.18),Color("e79a58"),true)
		for i in [-3,0,3]: ZONE.box(root,"Post",Vector3(i,.5,-2.75),Vector3(.18,1,.18),Color("723947"))
	else:
		for i in 7:
			var a:=TAU*i/7.
			var cap := piece("Cap%d"%(i%3),Vector3(sin(a)*2.,0,cos(a)*2.),root)
			cap.scale=Vector3.ONE*.48
			if not springs.has(root.position+cap.position): springs.append(root.position+cap.position)
