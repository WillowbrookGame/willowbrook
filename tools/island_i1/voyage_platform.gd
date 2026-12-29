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
	world.cone(root,c-Vector3.UP*.6,7.9,7.9,.64,TEAL,32)
	world.cone(root,c+Vector3.UP*.04,8.,8.,.32,WOOD,32)
	beam(Vector3(0,.16,(c.z+5)*.5),Vector3(5,.38,c.z-5),WOOD)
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

func detail(world,n: Node3D,c: Vector3) -> Array:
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
	for i in range(-15,16):
		var width := 2*sqrt(63.-pow(absf(i)*.5+.24,2))
		beam(c+Vector3(0,.365,i*.5),Vector3(width,.02,.47),Color("d89357") if i%3 else Color("e3a96d"))
	for side in [-1,1]:
		for z in ([5.5,12.5] if side<0 else [5.5,9,12.5]):
			beam(Vector3(side*2.37,.32,z),Vector3(.33,1.82,.33),DARK)
			beam(Vector3(side*2.37,1.26,z),Vector3(.38,.18,.38),CREAM)
		beam(Vector3(side*2.44,.17,9),Vector3(.24,.43,6),TEAL)
		for z in [-3,3]: posts.append(Vector3(-3.2+side*2,.56,z))
		# Swimming is reserved for S4. The ladder stays at the surveyed launch.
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
