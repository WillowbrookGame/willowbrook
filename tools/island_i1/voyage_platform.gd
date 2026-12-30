extends RefCounted
## Local coordinates are relative to the north berth. Group the painted
## timbers in one draw per level of detail, even when seen from the helm.
const CREAM := Color("fff3d2")
const TEAL := Color("078e98")
const RED := Color("ed4136")
const WOOD := Color("c98045")
const DARK := Color("684338")
var parts := []

func beam(p: Vector3,size: Vector3,color: Color,angle := 0.) -> void:
	parts.append([Transform3D(Basis(Vector3.BACK,angle).scaled_local(size),p),color])

func batch(parent: Node3D) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = parts.size()
	for i in parts.size():
		mm.set_instance_transform(i,parts[i][0])
		mm.set_instance_color(i,parts[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	node.material_override = paint
	parent.add_child(node)
	parts.clear()

func silhouette(world,root: Node3D,c: Vector3) -> void:
	# Leave a real opening over the moving S1 water. The continuous floor
	# collider below makes the flush glass safe to walk on.
	beam(Vector3(0,.16,9.25),Vector3(5,.38,8.5),WOOD)
	for i in range(-15,16):
		var edge := sqrt(64.-pow(absf(i)*.5+.24,2))
		var spans := [[-edge,-.7],[2.5,edge]] if abs(i)<=3 else [[-edge,edge]]
		for interval in spans:
			var w: float = interval[1]-interval[0]
			var p := c+Vector3(interval[0]+w*.5,0,i*.5)
			beam(p,Vector3(w,.66,.5),WOOD)
			beam(p+Vector3.UP*.345,Vector3(w,.04,.473),Color("d89357") if i%3 else Color("e3a96d"))
	# A striped sun shelter to one side, with room to walk down the middle.
	for side in [-1,1]:
		for z in [-3,3]:
			beam(c+Vector3(-3.2+side*2,2,z),Vector3(.21,3.5,.21),CREAM)
		for i in 9:
			beam(c+Vector3(-3.2+side*1.32,4.,(i-4)*.85),Vector3(2.87,.22,.855),TEAL if i%2==0 else CREAM,-side*.39)
		beam(c+Vector3(-3.2+side*2.64,3.32,0),Vector3(.14,.36,7.65),TEAL)
	# Red diver flag with a diagonal white band, readable from either side.
	var mast := c+Vector3(3.9,0,-2.)
	beam(mast+Vector3.UP*4.9,Vector3(.21,9.6,.21),DARK)
	beam(mast+Vector3(2,8.14,0),Vector3(4,2.55,.11),RED)
	beam(mast+Vector3(2,8.14,0),Vector3(4.38,.52,.14),CREAM,-.49)
	beam(mast+Vector3.UP*9.72,Vector3(.38,.32,.38),CREAM)
	batch(root)

func detail(world,n: Node3D,c: Vector3,deck: Dictionary) -> Array:
	var jetty := Node3D.new()
	n.add_child(jetty)
	jetty.position = Vector3(0,.36,(c.z+5)/2)
	world._slab(jetty,5,c.z-5)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var disk := CylinderShape3D.new()
	disk.radius = 7.9
	disk.height = .6
	collision.shape = disk
	floor_body.add_child(collision)
	floor_body.position = c+Vector3.UP*.06
	n.add_child(floor_body)
	var posts := [Vector3(3.9,.62,-2)]
	for i in 16:
		beam(Vector3(0,.355,5.25+i*.5),Vector3(5,.02,.47),WOOD if i%3 else Color("e0a269"))
	var glass := c+Vector3(.9,.38,0)
	for side in [-1,1]:
		beam(glass+Vector3(side*1.6,0,0),Vector3(.19,.1,3.69),TEAL)
		beam(glass+Vector3(0,0,side*1.75),Vector3(3.2,.1,.19),TEAL)
		for end in [-1,1]:
			beam(glass+Vector3(side*1.6,.06,end*1.75),Vector3(.21,.04,.21),CREAM)
		for k in 2:
			var glint := glass+Vector3(side*(1.14-k*.2),0,side*1.21)
			parts.append([Transform3D(Basis(Vector3.UP,-.72).scaled_local(Vector3(.05,.02,.77-k*.33)),glint),CREAM])
	for seat in deck.benches:
		var p: Vector3 = world.at(seat)
		for end in [-1,1]:
			posts.append(p-c+Vector3(0,.87,end*.62))
			beam(p+Vector3(0,.58,end*.84),Vector3(.72,.46,.15),DARK)
			beam(p+Vector3(0,1.04,end*1.06),Vector3(.91,.11,.13),CREAM)
			beam(p+Vector3(.28,.9,end*1.06),Vector3(.12,.35,.12),TEAL)
		beam(p+Vector3(0,.82,0),Vector3(.88,.18,2.22),TEAL)
		beam(p+Vector3(-.41,1.18,0),Vector3(.15,.72,2.23),TEAL)
		for j in range(-4,5):
			var stripe := CREAM if j%2==0 else Color("83dacf")
			beam(p+Vector3(-.32,1.21,j*.23),Vector3(.06,.54,.23),stripe)
	for j in range(-1,2):
		var p: Vector3 = world.at(deck.locker)+Vector3(0,0,j*1.02)
		posts.append(p-c+Vector3(0,1.,0))
		beam(p+Vector3(0,1.55,0),Vector3(1.08,2.38,1.02),CREAM)
		beam(p+Vector3(-.56,1.56,0),Vector3(.09,2.18,.93),[TEAL,Color("f2744d"),Color("217aab")][j+1])
		for k in 3: beam(p+Vector3(-.62,2.36-k*.11,0),Vector3(.04,.05,.51),DARK)
		beam(p+Vector3(-.64,1.41,.28),Vector3(.12,.34,.095),CREAM)
		beam(p+Vector3(-.62,1.92,0),Vector3(.03,.16,.33),CREAM)
	# A short springboard in the right-hand opening, clear of both rails.
	beam(c+Vector3(1.55,.45,7.43),Vector3(.86,.25,1.15),DARK)
	beam(c+Vector3(1.55,.58,7.97),Vector3(.94,.14,2.4),TEAL)
	for i in 3: beam(c+Vector3(1.55,.657,8.99-.17*i),Vector3(.88,.018,.065),CREAM)
	if not world.state.get("ocean",false):
		# A short lane of floating ropes marks the shallow swim area.
		var pool: Array = deck.pool
		var width: float = pool[2]+.62
		var end_z: float = pool[1]+pool[3]+.7
		for side in [-1,1]:
			beam(Vector3(side*width,-.09,end_z-3.5),Vector3(.055,.065,7.3),CREAM)
			for k in 6:
				beam(Vector3(side*width,-.04,end_z-7+k*1.4),Vector3(.28,.24,.44),RED if k%2 else CREAM)
		beam(Vector3(0,-.09,end_z),Vector3(width*2,.065,.055),CREAM)
		for k in range(-2,3): beam(Vector3(k*width/3,-.04,end_z),Vector3(.44,.24,.28),CREAM if k%2 else RED)
	for side in [-1,1]:
		for z in ([5.5,12.5] if side<0 else [5.5,9,12.5]):
			beam(Vector3(side*2.37,.32,z),Vector3(.33,1.82,.33),DARK)
			beam(Vector3(side*2.37,1.26,z),Vector3(.38,.18,.38),CREAM)
		beam(Vector3(side*2.44,.17,9),Vector3(.24,.43,6),TEAL)
		for z in [-3,3]: posts.append(Vector3(-3.2+side*2,.56,z))
		# The ladder stays at the surveyed launch.
		beam(c+Vector3(side*.64,.1,8.),Vector3(.13,2.8,.14),CREAM)
		beam(c+Vector3(side*.64,1.44,7.6),Vector3(.13,.14,.9),CREAM)
		beam(c+Vector3(side*.64,.9,7.2),Vector3(.13,1.15,.14),CREAM)
	for i in 5: beam(c+Vector3(0,.35-i*.37,8.),Vector3(1.22,.11,.19),TEAL)
	for i in 20:
		if i in [0,9,10,11]: continue
		var a := TAU*i/20.
		var p := c+Vector3(sin(a),0,cos(a))*7.59
		beam(p+Vector3.UP*.86,Vector3(.22,1.17,.22),DARK)
		beam(p+Vector3.UP*1.48,Vector3(.28,.11,.28),CREAM)
		if i in [8,19]: continue
		var basis := Basis(Vector3.UP,a+PI/20.)
		var center := c+basis*Vector3(0,1.28,7.5)
		parts.append([Transform3D(basis.scaled_local(Vector3(2.4,.14,.14)),center),CREAM])
	batch(n)
	return posts

# This hull is never a seat or an obstacle. Only its visual lifetime is
# synchronized, so clients entering range partway through see the same exit.
static func sail_away(world,root: Node3D,berth: Vector3) -> Dictionary:
	var hull: Node3D = world.prop(root,"island-offshore-charter",Vector3.ZERO,1.9)
	var colors := {}
	for part: MeshInstance3D in hull.find_children("*","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var m := part.get_active_material(i) as StandardMaterial3D
			if not m: continue
			if not colors.has(m):
				colors[m] = m.duplicate()
				colors[m].transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			part.set_surface_override_material(i,colors[m])
	return {"hull":hull,"colors":colors.values(),"berth":berth}

static func animate(exit: Dictionary,t: float) -> void:
	# Pause alongside for the handoff. Reverse straight past the last post
	# before swinging the bow around to head out to sea.
	var run := maxf(0.,t-4.)
	var back := maxf(0.,t-.75)
	exit.hull.position = exit.berth+Vector3(run*run*1.8,-.646,-back*5.)
	exit.hull.rotation.y = smoothstep(3.4,5.3,t)*2.35
	for paint in exit.colors: paint.albedo_color.a = 1.-smoothstep(5.,8.,t)
