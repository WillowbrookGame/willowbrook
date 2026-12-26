extends Node3D
const Art := preload("res://game/dino/art.gd")
const Field := preload("res://game/dino/field.gd")
const P := preload("res://game/snowbell/shapes.gd")
var r: Field
var view: Camera3D
const Yard := preload("res://game/dino/towyard.gd")
var yard: Yard
var fossil: MeshInstance3D
var clock := 0.

func start(run: Field,camera: Camera3D,people: Array) -> void:
	r = run
	view = camera
	var p := P.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = r.course
	if r.mode==Field.DIG:
		view.projection = Camera3D.PROJECTION_ORTHOGONAL
		view.size = 11.
		view.position = Vector3(0,0,13)
		view.rotation = Vector3.ZERO
		p.box(Vector3(0,0,-2.42),Vector3(90,42,1),Color("ac6738"))
		p.box(Vector3(0,0,-1.92),Vector3(7.3,7.3,.31),Color("76452a"))
		for j in 275:
			var pos := Vector3(rng.randf_range(-15.,15.),rng.randf_range(-7.,7.),-1.73)
			p.ball(pos,Vector3(.14,.09,.07)*rng.randf_range(.3,1.42),Color("c58a4c"),5)
		for s: int in [-1,1]:
			for i in 8:
				var pos := Vector3(s*rng.randf_range(5.72,10.),i*1.64-6.,-1.55)
				Art.part(self,"Fern%d"%(r.tier%3) if i%2 else "Bluff0",pos,i,1.)
		fossil = Art.part(self,"Bone%d"%r.tier,Vector3.ZERO,1.43)
		var box := fossil.transform*fossil.get_aabb()
		var factor := 5.46/maxf(box.size.x,box.size.y)
		fossil.scale = Vector3.ONE*factor
		fossil.position = -box.get_center()*factor
	else:
		yard = Yard.new()
		add_child(yard)
		yard.setup(r,view,people)
		show()
		return
	Art.batch(self)
	p.put(self,"Worksite")
	show()
	present(0.)

func present(dt: float) -> void:
	clock += dt
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if r.mode==Field.DIG:
		view.size = maxf(11.,7.88/aspect)
		fossil.rotation.z = sin(clock*23.)*.004*r.hit
		return
	yard.present(dt)

func clear() -> void:
	view.projection = Camera3D.PROJECTION_PERSPECTIVE
	for node in get_children():node.free()
	r = null
	yard = null
	hide()
