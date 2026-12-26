extends Node3D
const Art := preload("res://game/dino/art.gd")
const Field := preload("res://game/dino/field.gd")
const P := preload("res://game/snowbell/shapes.gd")
const Trail := preload("res://game/dino/trail.gd")
var r: Field
var view: Camera3D
var truck: Art.Jeep
var line := []
var drums := []
var posts: Node3D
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
		var land := Color(Trail.GRASS[r.tier])
		p.box(Vector3(0,-.52,0),Vector3(80,1.,80),land)
		p.box(Vector3(0,0,0),Vector3(11.,.06,16.),Color("a7643a"))
		for i in 37:
			var at := Vector3(rng.randf_range(-4.4,4.4),0,rng.randf_range(-6.,5.))
			p.ball(at,Vector3(rng.randf_range(.46,1.6),.109,.62),Color("75412c"),8)
		for side: int in [-1,1]:
			for i in 15:
				var pos := Vector3(side*rng.randf_range(8.,15.),0,i*2.16-19.)
				Art.part(self,"Bluff%d"%(r.tier%3),pos,i,rng.randf_range(1.,3.))
				if i%3==0:Art.part(self,"Tree%d"%(r.tier%3),pos,i,1.67)
				Art.part(self,"Fern%d"%(r.tier%3),Vector3(side*6.64,0,pos.z),i,.8)
			for j in 10:
				var post := Vector3(side*5.62,0,j*1.53-7.24)
				p.bar(post,post+Vector3.UP*.87,.13,P.INK)
				p.box(post+Vector3.UP*.87,Vector3(.21,.24,.22),P.GOLD)
		for i in 10:Art.part(self,"Bluff0",Vector3(i*4-18,0,-23),i,5.38)
		Art.Creature.new(self,r.tier*2,Vector3(-6.91,0,-5.26),1.13,1.14)
		Art.Creature.new(self,r.tier*2+1,Vector3(6.81,0,-3.31),.91,-1.33,true)
		Art.part(self,"WinchRig",Vector3(0,.14,7.7))
		for n in 3:
			var base := Vector3((n-1)*4.,.1,5.45)
			drums.append(base)
			Art.part(self,"Pulley",base)
			p.cone(base,.118,.94,.94,Color("543323"),12)
			var cable := P.new()
			cable.bar(Vector3.ZERO,Vector3.FORWARD,.103,P.GOLD)
			line.append(cable.put(self,"Tow line"))
		var target: Array = people.duplicate(true)
		target[0].paint = (r.tier+1)%4
		truck = Art.Jeep.new(self,target)
		truck.rotation.y = PI
		posts = Node3D.new()
		add_child(posts)
		var marker := P.new()
		for s: int in [-1,1]:
			var pole := Vector3(1.73*s,0,0)
			marker.bar(pole,pole+Vector3.UP*1.72,.13,P.SNOW)
			marker.ball(pole+Vector3.UP*1.76,Vector3.ONE*.28,P.MINT)
			marker.tri(pole+Vector3.UP*1.68,pole+Vector3.UP*.96,pole+Vector3(.86*s,1.39,0),P.MINT)
		marker.put(posts,"Safe passage")
	Art.batch(self)
	p.put(self,"Worksite")
	show()
	present(0.)

func _segment(i: int,a: Vector3,b: Vector3) -> void:
	var beam: Node3D = line[i]
	beam.position = a
	beam.look_at(b)
	beam.scale.z = a.distance_to(b)

func present(dt: float) -> void:
	clock += dt
	var aspect := get_viewport().get_visible_rect().size.aspect()
	if r.mode==Field.DIG:
		view.size = maxf(11.,7.88/aspect)
		fossil.rotation.z = sin(clock*23.)*.004*r.hit
		return
	view.fov = 68 if aspect<1. else 47
	view.position = Vector3(0,16.,16.) if aspect<1. else Vector3(0,15.7,17.4)
	view.look_at(Vector3(0,0,-.75))
	var progress := (r.points+float(r.advance)/r.SPAN)/r.goal
	var dest := Vector3(r.x*.033,.07,-5.45+progress*7.78)
	truck.position = dest if not dt else truck.position.lerp(dest,1.-exp(-22*dt))
	truck.body.rotation.z = sin(clock*17.)*(r.strain+.4)*.007
	truck.rotation.y = PI-clampf((r.anchor*100-r.x)*.003,-.37,.37)
	for tire in truck.wheels:tire.rotation.x = progress*16.
	var aim: int = r.marks[mini(r.goal-1,r.points)]
	posts.position = Vector3(aim*3.3,.12,-5.45+(r.points+1.)/r.goal*7.78)
	var a := Vector3(0,1.38,7.49)
	var b: Vector3 = drums[r.anchor+1]+Vector3.UP
	var c := truck.to_global(Vector3(0,.76,-2.03))
	var middle := b.lerp(c,.5)-Vector3.UP*maxf(0.,.88-r.force*.019)
	_segment(0,a,b)
	_segment(1,b,middle)
	_segment(2,middle,c)

func clear() -> void:
	view.projection = Camera3D.PROJECTION_PERSPECTIVE
	for node in get_children():node.free()
	r = null
	line.clear()
	drums.clear()
	hide()
