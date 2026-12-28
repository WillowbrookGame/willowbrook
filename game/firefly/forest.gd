extends Node3D
## Build the undergrowth in batches. Only the clearings and the foreground need physics.
const TRAIL := preload("res://game/firefly/trail.gd")
const KIT := preload("res://game/firefly/woodland.glb")
const WATER := preload("res://game/firefly/creek.gdshader")
const GLOW := preload("res://game/firefly/glow.gdshader")
const BOUNDS := Vector2(35,31)
# Local centres shared with the two canvas shells in build_woods.py.
const TENTS := TRAIL.TENTS
const GREEN := Color("255765")
const PATH := Color("a07879")
var rng := RandomNumberGenerator.new()
var meshes: Dictionary[String, Mesh] = {}
var _batch := {}
var _lights: Array[Vector3] = []
var _params: Array[Color] = []
var _colors: Array[Color] = []
var water := ShaderMaterial.new()
var glow := ShaderMaterial.new()
var sky := ShaderMaterial.new()
var springs: Array[Vector3] = []
var _trails: Array[PackedVector2Array] = []
var _canopy: Array[Vector2] = []
var foxes: Array[Node3D] = []
var firelight: OmniLight3D
var _fire_origin: Vector3
var crackle: AudioStreamPlayer
var _env: Environment
var _sun: DirectionalLight3D
var _clock := 0.0
var _ripple := 2.0
var _falls: MeshInstance3D
var _foam: Array[MeshInstance3D] = []

# The standalone map drains the same jobs synchronously. The connected
# trail advances one job per frame, including one strip of terrain.
var connected := false
var _row := -38
var _verts := PackedVector3Array()
var _colors_ground := PackedColorArray()
var _indices := PackedInt32Array()
var job := "kit"

func grow(env: Environment, sun: DirectionalLight3D) -> void:
	while job != "ready":
		grow_step(env,sun)


func grow_step(env: Environment, sun: DirectionalLight3D) -> void:
	match job:
		"kit":
			_unpack(env,sun)
			_paths()
			job = "trees"
		"trees":
			_trees()
			job = "terrain"
		"terrain":
			_rows()
			if _row == 39: job = "meadow"
		"meadow":
			_meadow()
			job = "creek"
		"creek":
			_creek()
			job = "landmarks"
		"landmarks":
			_landmarks()
			job = "batches"
		"batches":
			_flush()
			if not connected: TRAIL.gate($TownGate, "Willowbrook")
			for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			job = "ready"


func _unpack(env: Environment, sun: DirectionalLight3D) -> void:
	rng.seed = 650
	var kit := KIT.instantiate()
	for node: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		meshes[node.name] = node.mesh
	kit.free()
	var baked := TRAIL.paint()
	for mesh in meshes.values():
		mesh.surface_set_material(0,baked)
	for node: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		node.material_override = baked
	_light(env, sun)


func _light(env: Environment, sun: DirectionalLight3D) -> void:
	_env = env
	_sun = sun
	sky.shader = preload("res://game/firefly/twilight.gdshader")
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.ambient_light_color = Color("ccd7ff")
	env.ambient_light_energy = .63
	env.ambient_light_sky_contribution = 0
	sun.shadow_enabled = false
	sun.light_color = Color("ffe1cd")
	sun.light_energy = .49
	env.fog_enabled = true
	if not connected: env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color("7368ac")
	env.fog_light_energy = .86
	env.fog_depth_begin = 6
	env.fog_depth_end = 65
	env.fog_depth_curve = 1.57
	env.fog_density = .029 if connected else .96
	env.fog_sky_affect = .16 if connected else .04


func piece(id: String, at: Vector3, parent: Node3D = self) -> MeshInstance3D:
	var model := MeshInstance3D.new()
	model.mesh = meshes[id]
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.position = at
	parent.add_child(model)
	return model


func _place(id: String, at: Vector3, size: float) -> void:
	if connected and at.z>30: return
	# Draw the entry, creek and far bank independently on the long trail.
	var key := id
	if connected:
		key += "_%d" % (0 if at.z>16 else (1 if at.z>3 else 2))
	if not _batch.has(key): _batch[key] = []
	var basis := Basis(Vector3.UP, rng.randf()*TAU).scaled(Vector3.ONE*size)
	# Consume the same rotation even for skipped plants so the seeded forest,
	# rocks and fireflies outside camp keep their exact placements.
	var pose := Transform3D(basis,at)
	if (id.begins_with("Brush") or id.begins_with("Cap") or id=="Rock") and at.distance_squared_to($Camp.position)<144.:
		var bounds: AABB=pose*meshes[id].get_aabb()
		for centre: Vector3 in TENTS:
			# Include the sloping canvas edges, the rear and the front guy ropes.
			var start: Vector3=$Camp.position+centre-Vector3(2.26,.12,2.26)
			if bounds.intersects(AABB(start,Vector3(4.52,3.12,5.46))): return
	_batch[key].append(pose)


func _spark(at: Vector3, size: float, color := Color("ffc045"), speed := 0.0, wing := -1.0) -> void:
	_lights.append(at)
	_params.append(Color(rng.randf() if wing < 0 else wing,speed,size,1 if wing>=0 else 0))
	_colors.append(color)


func _flush() -> void:
	for id: String in _batch:
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = meshes[id.get_slice("_",0) if connected else id]
		batch.instance_count = _batch[id].size()
		for i in batch.instance_count:
			batch.set_instance_transform(i,_batch[id][i])
		var group := MultiMeshInstance3D.new()
		group.name = id
		if connected: group.set_meta("band",int(id.get_slice("_",1)))
		group.multimesh = batch
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_batch.clear()
	var swarm := MultiMesh.new()
	swarm.transform_format = MultiMesh.TRANSFORM_3D
	swarm.use_colors = true
	swarm.use_custom_data = true
	swarm.mesh = QuadMesh.new()
	swarm.instance_count = _lights.size()
	for i in _lights.size():
		swarm.set_instance_transform(i,Transform3D(Basis.IDENTITY,_lights[i]))
		swarm.set_instance_custom_data(i,_params[i])
		swarm.set_instance_color(i,_colors[i])
	var flies := MultiMeshInstance3D.new()
	flies.name = "Fireflies"
	flies.multimesh = swarm
	glow.shader = GLOW
	flies.material_override = glow
	flies.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flies.extra_cull_margin = 6
	add_child(flies)


func _xz(p: Vector3) -> Vector2:
	return Vector2(p.x,p.z)


func _paths() -> void:
	var camp := _xz($Camp.position)+Vector2(1,3)
	var willow := _xz($WishingTree.position)+Vector2(0,3)
	var deck := _xz($Treehouse.position)+Vector2(0,4)
	var gate := _xz($TownGate.position)
	var bridge := _xz($Bridge.position)
	var pier := _xz($Mill.position)+Vector2(0,4)
	_trails = [
		PackedVector2Array([gate,Vector2(0,24),Vector2(-2,18),Vector2(0,12),Vector2(-3,7),
			bridge,Vector2(-3,-7),Vector2(-6,-14),willow]),
		PackedVector2Array([Vector2(-2,18),Vector2(-9,20),camp,Vector2(-24,11),Vector2(-25,5),
			Vector2(-24,-6),Vector2(-19,-13),Vector2(-13,-17),willow]),
		PackedVector2Array([willow,Vector2(7,-19),Vector2(13,-13),deck,Vector2(24,-7),
			Vector2(24,6),Vector2(18,14),Vector2(10,16),Vector2(0,12)]),
		PackedVector2Array([camp,Vector2(-11,9),Vector2(-3,7),Vector2(3,7),pier]),
		PackedVector2Array([deck,Vector2(10,-9),Vector2(6,-6),Vector2(-3,-7)]),
		PackedVector2Array([Vector2(18,14),Vector2(14,8),Vector2(3,7)])]


func _distance(point: Vector2) -> float:
	var nearest := INF
	for line in _trails:
		for j in range(1,line.size()):
			var p := Geometry2D.get_closest_point_to_segment(point,line[j-1],line[j])
			nearest = minf(nearest,p.distance_squared_to(point))
	return sqrt(nearest)


func _trees() -> void:
	# Two rings of taller silhouettes beyond the playable glades.
	for i in 132:
		var a := i*TAU/66.0
		var v := Vector2.from_angle(a)
		v *= maxf(1,1/maxf(absf(v.x),absf(v.y)))
		var p := v*(Vector2(38,34)+Vector2.ONE*((6 if i>=66 else 0)+rng.randf_range(-1,2)))
		_place("Fir%d"%(i%4),Vector3(p.x,-1,p.y),rng.randf_range(.9,1.85))
	for i in 410:
		var p := Vector2(rng.randf_range(-34,34),rng.randf_range(-30,30))
		if absf(p.y)<5 or _distance(p)<3.9: continue
		if p.distance_to(Vector2(-4,-11))<4.9: continue
		if p.distance_to(_xz($Camp.position))<7.8 or p.distance_to(_xz($WishingTree.position))<7: continue
		if p.distance_to(_xz($Treehouse.position))<6 or p.distance_to(_xz($Falls.position))<8: continue
		if p.distance_to(Vector2(-18,-14))<6 or p.distance_to(Vector2(21,14))<6: continue
		var clear := true
		for other in _canopy:
			if p.distance_squared_to(other)<17: clear = false; break
		if not clear: continue
		_canopy.append(p)
		var at := Vector3(p.x,0,p.y)
		var s := rng.randf_range(.79,1.53)
		_place("Fir%d"%(i%4),at,s)
		TRAIL.solid(self,at+Vector3.UP*2,Vector3(.78*s,4,.78*s))
		if i%2: _place("Rock",at+Vector3(.59,0,.39),rng.randf_range(.55,1.44))


func _ground_color(p: Vector2) -> Color:
	var path := _distance(p)
	var c := GREEN.lerp(Color("418477"),.46+.26*sin(p.x*.51)+.24*sin(p.y*.72))
	c = c.lerp(PATH,1-smoothstep(1.17,2.05,path+rng.randf_range(-.28,.28)))
	var shade := 1.0
	for tree in _canopy:
		var d := tree.distance_squared_to(p)
		if d < 16:
			shade = minf(shade,.59+.41*smoothstep(.0,16.,d))
	c = c.lerp(Color("f48142"),.88*(1-smoothstep(1.,6.,p.distance_to(_xz($Camp.position)+Vector2(0,2)))))
	c = c.lerp(Color("ad6898"),.65*(1-smoothstep(2.,9.,p.distance_to(_xz($WishingTree.position)))))
	return c * Color(shade,shade,shade) * Color.WHITE.lerp(Color(.83,.86,.94),rng.randf())


func _rows() -> void:
	# One vertex-coloured carpet, including the sloping banks of the ford.
	var end := mini(_row+4,39)
	for z in range(_row,end):
		for x in range(-43,44):
			var p := Vector2(x+rng.randf_range(-.31,.31),z)
			if abs(z)>4: p.y += rng.randf_range(-.29,.29)
			var h := clampf(abs(z)-4,-2,0)*.425
			if connected and z>=22: h += .016
			var i := _verts.size()
			_verts.append(Vector3(p.x,h,p.y))
			_colors_ground.append(_ground_color(p))
			if z>-38 and x>-43 and (not connected or z<=30): _indices.append_array([i-88,i-1,i,i-88,i,i-87])
	_row = end


func _meadow() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_COLOR] = _colors_ground
	arrays[Mesh.ARRAY_INDEX] = _indices
	var ground := ArrayMesh.new()
	ground.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var grass := TRAIL.paint()
	grass.vertex_color_use_as_albedo = true
	grass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground.surface_set_material(0,grass)
	var meadow := MeshInstance3D.new()
	meadow.mesh = ground
	_verts.clear()
	_colors_ground.clear()
	_indices.clear()
	add_child(meadow)
	for side in [-1,1]:
		if connected and side==1:
			TRAIL.solid(self,Vector3(0,-.5,17),Vector3(80,1,26))
		else:
			TRAIL.solid(self,Vector3(0,-.5,side*21),Vector3(80,1,34))
		TRAIL.solid(self,Vector3(0,-.425-.055,side*3),Vector3(80,.1,2.19),Vector3(-side*atan(.425),0,0))
	TRAIL.solid(self,Vector3(0,-1.35,0),Vector3(80,1,4.1))
	for line in _trails:
		for j in range(1,line.size()):
			var a := line[j-1]
			var b := line[j]
			for k in int(a.distance_to(b)*2):
				var p := a.lerp(b,rng.randf())+(a-b).normalized().orthogonal()*rng.randf_range(-1.47,1.47)
				if absf(p.y)>4.8:
					_place("Gravel",Vector3(p.x,.004,p.y),rng.randf_range(.41,1.1))
	for j in 1250:
		var p := Vector2(rng.randf_range(-35,35),rng.randf_range(-31,31))
		if absf(p.y)<4 or _distance(p)<1.65: continue
		if p.distance_to(_xz($Camp.position))<5: continue
		var pos := Vector3(p.x,0,p.y)
		var kind := j%3 if j%2 else 0
		_place("Brush%d"%kind,pos,rng.randf_range(.54,1.41))
		if j%5==0:
			_place("Cap%d"%(j%3),pos,rng.randf_range(.11,.38))
		if j%4==0: _spark(pos+Vector3.UP*rng.randf_range(.52,2.94),rng.randf_range(.57,1.15),Color("ffe461"),rng.randf_range(.57,1.63))
	for i in 100:
		var at := Vector3(rng.randf_range(-9,9),rng.randf_range(.66,4.2),rng.randf_range(-5,22))
		_spark(at,.75,Color("ffef71") if i%3 else Color("59ffdf"),rng.randf_range(.41,1.22),i/100.0)
	for i in 24:
		var at := Vector3(rng.randf_range(-5,13),rng.randf_range(.8,3),rng.randf_range(-4,5))
		_spark(at,.84,Color("ffbb39"),1.3,i/24.0)
		_params[-1].a = 2.


func _plane(at: Vector3, size: Vector2, mat: ShaderMaterial) -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = size
	plane.subdivide_width = 110
	plane.subdivide_depth = 8
	sheet.mesh = plane
	sheet.material_override = mat
	add_child(sheet)
	sheet.position = at
	return sheet


func _creek() -> void:
	water.shader = WATER
	_plane(Vector3(0,-.32,0),Vector2(81,7),water)
	var spray := ShaderMaterial.new()
	spray.shader = WATER
	spray.set_shader_parameter("cascade",true)
	_falls = _plane($Falls.position+Vector3(3,3.05,0),Vector2(7,6),spray)
	_falls.rotation.z = PI*.5
	for i in 3:
		_foam.append(piece("Foam",$Falls.position+Vector3(3.24,-.25,-3+i*2.1)))
	for i in 90:
		var x := rng.randf_range(-26,35)
		var s := -1 if i%2 else 1
		if absf(x+3)<3 or absf(x-4)<4 or absf(x-24)<2: continue
		var p := Vector3(x,-.32,s*rng.randf_range(2.89,3.38))
		_place("Rock",p,rng.randf_range(.32,1.17))
		if i%3: _place("Pad",p-Vector3(0,-.035,s*1.32),rng.randf_range(.59,1.07))
	for i in range(-3,4):
		_place("Rock",Vector3(24+.38*sin(1.5*i),-.59,i*1.08),.78)
	_banks()


func _banks() -> void:
	for x in [-1.77,1.77]:
		for z in [-4.36,0,4.36]: _spark($Bridge.position+Vector3(x,1.48,z),2.71)
		TRAIL.solid($Bridge,Vector3(x,.51,0),Vector3(.19,1.12,8.83))
	TRAIL.solid($Bridge,Vector3(0,-.02,0),Vector3(3.81,.22,8.4))
	TRAIL.solid($Mill,Vector3(0,-.132,3.59),Vector3(4.09,.43,2.65))
	for x in [-3.02,3.02]:
		_spark($Mill.position+Vector3(x,3.99,1.4),3.9)
		TRAIL.solid($Mill, Vector3(x,1.51,1.4),Vector3(.29,4,.29))
	TRAIL.solid($Mill,Vector3(0,1.54,0),Vector3(4.17,4.6,2.35))
	for s in [-1,1]:
		TRAIL.solid($Falls,Vector3(-1,3,s*5),Vector3(9,8,4.2))
		_spark($Falls.position+Vector3(.61,.69,s*1.86),5.3,Color("9742ff"))
	TRAIL.solid($Falls,Vector3(-5,3,0),Vector3(3,8,7))
	TRAIL.solid($Falls,Vector3(-1,6.4,0),Vector3(7,2.6,6))


func _landmarks() -> void:
	TRAIL.solid($WishingTree,Vector3(0,3,0),Vector3(2,6,2))
	for i in 28:
		var a := TAU*i/28
		_spark($WishingTree.position+Vector3(5.7*cos(a),rng.randf_range(2.6,7),5.7*sin(a)),2.5,Color("ff98b8"),.45)
	TRAIL.camp_collision($Camp)
	var pit: Vector3 = $Camp.position+Vector3(0,.82,2)
	_spark(pit,6.3,Color("ff6518"))
	_hearth(pit)
	_ridge()
	_wildlife()


func _ridge() -> void:
	TRAIL.solid($Treehouse,Vector3(0,4,-1.62),Vector3(2.18,9,2.23))
	TRAIL.solid($Treehouse,Vector3(0,3.87,0),Vector3(7.61,.26,6.63))
	TRAIL.solid($Treehouse,Vector3(0,7.61,0),Vector3(4.93,1.54,4.81))
	for side in [-1,1]:
		TRAIL.solid($Treehouse,Vector3(side*2.31,5.43,-.4),Vector3(.18,2.86,4.2))
		TRAIL.solid($Treehouse,Vector3(side*1.61,5.43,1.62),Vector3(1.45,2.86,.2))
		_spark($Treehouse.position+Vector3(side*1.58,5.6,1.97),3.4)
		_spark($Treehouse.position+Vector3(side*3.64,6.5,3),3.7)
	var start: Vector3 = to_local($Treehouse/Zipline.global_position)+Vector3.UP*2.1
	var finish: Vector3 = $Landing.position+Vector3.UP*2.1
	# Cantilevered supports keep both ends clear of the rider.
	for p: Vector3 in [start,finish]:
		var height := 2.49 if p==start else 2.29
		ZONE.box(self,"ZipPost",p+Vector3(-1.14,.18-height*.5,0),Vector3(.15,height,.15),Color("9c6050"))
		ZONE.box(self,"ZipArm",p+Vector3(-.54,0,0),Vector3(1.34,.14,.15),Color("b3744e"))
	ZONE.box(self,"SkyWire",(start+finish)*.5,Vector3(.035,.035,start.distance_to(finish)),Color("eed18b"))
	$SkyWire.look_at(to_global(finish))


func _wildlife() -> void:
	for p in [Vector3(-18,0,-10),Vector3(-14,0,-15),Vector3(-20,0,-18),Vector3(20,0,17),Vector3(23,0,13)]:
		_place("Cap%d"%(springs.size()%3),p,1)
		TRAIL.solid(self,p+Vector3.UP*.77,Vector3(1.62,1.61,1.62))
		springs.append(p)
		_spark(p+Vector3.UP,3,Color("f669b1"))
	for p in [Vector3(-13,0,15),Vector3(9,0,-15),Vector3(24,0,18)]:
		var fox: Node3D
		if foxes.is_empty():
			fox = preload("res://game/firefly/maple.glb").instantiate()
			add_child(fox)
			fox.position = p
			fox.scale = Vector3.ONE*1.52
			var animator: AnimationPlayer = fox.get_node("AnimationPlayer")
			for clip in animator.get_animation_list():
				if clip!="RESET": animator.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
			animator.play("idle")
		else:
			fox = piece("Fox",p)
		foxes.append(fox)


func _hearth(pit: Vector3) -> void:
	# The scenery is vertex-painted. Add a little reflected firelight to the
	# stone ring, logs and tents without putting them in the lighting pass.
	var reflected := ShaderMaterial.new()
	reflected.shader=preload("res://game/firefly/firelight.gdshader")
	reflected.set_shader_parameter("pit",to_global(pit))
	for mesh: MeshInstance3D in $Camp.find_children("*","MeshInstance3D",true,false):
		mesh.material_override=reflected
	var hearth := preload("res://game/firefly/hearth.glb").instantiate()
	add_child(hearth)
	hearth.position = pit-Vector3.UP*.47
	var flames := ShaderMaterial.new()
	flames.shader = preload("res://game/firefly/flame.gdshader")
	hearth.get_node("Flames").material_override = flames
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = 48
	for i in batch.instance_count:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),1))
	var sparks := MultiMeshInstance3D.new()
	sparks.multimesh = batch
	sparks.extra_cull_margin = 5.
	sparks.position = pit
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://game/firefly/embers.gdshader")
	sparks.material_override = ink
	add_child(sparks)
	var warmth := ShaderMaterial.new()
	warmth.shader = preload("res://game/firefly/warmth.gdshader")
	var wash := MeshInstance3D.new()
	var disc := PlaneMesh.new()
	disc.size = Vector2(10,10)
	wash.mesh = disc
	wash.position = pit-Vector3.UP*.808
	wash.material_override = warmth
	add_child(wash)
	_fire_origin = pit+Vector3.UP*.46
	# Streamed camps keep the painted flicker and the additive ground glow.
	if not connected:
		firelight = OmniLight3D.new()
		firelight.light_color = Color("ff9b4c")
		firelight.omni_range = 6.8
		firelight.position = _fire_origin
		firelight.shadow_enabled = false
		add_child(firelight)
	crackle = AudioStreamPlayer.new()
	crackle.stream = preload("res://game/firefly/crackle.wav")
	crackle.volume_db = -64
	add_child(crackle)
	crackle.play()


func evening(phase: float) -> void:
	var night := smoothstep(0,.26,phase)*(1.-smoothstep(.67,.88,phase))
	var dawn := smoothstep(.70,.9,phase)*(1.-smoothstep(.9,1.,phase))
	sky.set_shader_parameter("night",night)
	sky.set_shader_parameter("dawn",dawn)
	_env.fog_light_color = Color("7368ac").lerp(Color("423d83"),night).lerp(Color("e09480"),dawn)
	_env.ambient_light_energy = .63-.17*night+.16*dawn
	_sun.light_energy = .49-.24*night+.17*dawn


const ZONE := preload("res://game/zone_geometry.gd")

func animate(delta: float, at: Vector3, festival: float) -> void:
	_clock += delta
	for fox in foxes:
		if fox==foxes[0]: continue
		var d := at-fox.position
		if d.length_squared()<120 and d.length_squared()>.01:
			fox.rotation.y = lerp_angle(fox.rotation.y,atan2(d.x,d.z),minf(1,delta*3))
		fox.scale.y = 1+.044*sin(_clock*3.1+fox.position.x)
	var distance := at.distance_to(_fire_origin)
	if firelight:
		firelight.visible = distance<14
		firelight.light_energy = 2.05+.18*sin(_clock*6.2)+.12*sin(_clock*11.1)
	if crackle: crackle.volume_db = lerpf(-5,-64,smoothstep(1,16,distance))
	# Don't strand the third-person camera outside the curtain of water.
	var eye := to_local(get_viewport().get_camera_3d().global_position)
	if _falls:
		var edge := _falls.position.x
		_falls.visible = (eye.x-edge)*(at.x-edge)>0 and absf(eye.x-edge)>.31
	for i in _foam.size():
		_foam[i].position.y = -.25+.12*sin(_clock*5.5+i*2.1)
		_foam[i].scale.y = 1.15+.4*sin(_clock*7.1+i*1.5)
	if glow.get_shader_parameter("festival")!=festival:
		for mat in [water,glow,sky]: mat.set_shader_parameter("festival",festival)
	_ripple += delta
	if _ripple>1.04 and at.y < -.22:
		_ripple = 0
		water.set_shader_parameter("feet",Vector2(at.x,at.z))
	if _ripple<1.2: water.set_shader_parameter("step_time",_ripple)
