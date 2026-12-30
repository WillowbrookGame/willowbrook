extends RefCounted
## One survey and obstacle layout for the shared ocean and voyage fallback.
const PIER := Color("a56642")
const WHITE := Color("f6ffff")
const PINE := Color("24796e")
const ICE := Color("8dc6e9")
const INK := Color("103646ed")
const GOLD := Color("ffdb82")

static func silhouette(v,root: Node3D,c: Vector3,d: Dictionary) -> void:
	var sand := Color(d.colors[0])
	var trim := Color(d.colors[1])
	v.cone(root,c-Vector3.UP*2,d.radius,d.radius-2,2.35,sand,24)
	v.cone(root,c+Vector3.UP*.35,d.radius-6,d.radius-6,.009,Color("9ac46b"),20)
	if d.shape=="lighthouse":
		var base := c+Vector3(-8,.35,4)
		v.cone(root,base,4,3,2,ICE)
		for j in 5:
			v.cone(root,base+Vector3.UP*(2+3*j),3-j*.3,2.7-j*.3,3,WHITE if j%2==0 else trim,14)
		v.cone(root,base+Vector3.UP*17,2.4,2.4,.55,INK)
		var lamp = v.cone(root,base+Vector3.UP*17.55,1.56,1.56,2.6,GOLD)
		if v.account and "world_light" in v.account and v.account.world_light.active:
			lamp.material_override = v.account.world_light.lamp(lamp.material_override)
		v.cone(root,base+Vector3.UP*20.15,2.45,.12,2.1,trim)

static func detail(v,n: Node3D,c: Vector3,d: Dictionary) -> Array:
	var length := c.z
	var green := Color(d.colors[2])
	var keep_out := [Vector3(-5,1.6,-8),Vector3(5,1.6,-8)]
	if d.shape=="lighthouse": keep_out.append(Vector3(-8,4.2,4))
	# The boardwalk overlaps the walkable shelf. Verify both before admitting crews.
	var jetty := Node3D.new()
	n.add_child(jetty)
	jetty.position = Vector3(0,.36,(length+5)/2)
	v._slab(jetty,5,length-5)
	var body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var disk := CylinderShape3D.new()
	disk.radius = d.radius-2
	disk.height = .6
	collision.shape = disk
	body.add_child(collision)
	body.position = c+Vector3.UP*.05
	n.add_child(body)
	for z in range(5,int(length)-6):
		v.box(n,Vector3(0,.23,z+.5),Vector3(5,.26,.967),Color("b57845") if z%3 else Color("cc9156"))
		if z%4==1 and z<length-d.radius+4:
			for side in [-1,1]:
				v.cone(n,Vector3(side*2.32,-1,z+.25),.18,.18,2.3,PIER)
				v.cone(n,Vector3(side*2.32,1.3,z+.25),.19,.19,.18,WHITE)
	for j in 16:
		var a := TAU*j/16.
		if absf(sin(a))<.31 and cos(a)<0: continue
		var p: Vector3 = c+Vector3(sin(a),0,cos(a))*(d.radius-5-j%4)
		keep_out.append(Vector3(p.x,1.6,p.z-c.z))
		v.cone(n,p,1.7,.64,1+j%3,Color("7e9396"))
		if j%3==1: continue
		v.cone(n,p,.35,.26,3,PIER)
		for i in 3: v.cone(n,p+Vector3.UP*(1.5+i*1.7),2.8-i*.55,.12,4+j%2,green if i<2 else PINE)
	for side in [-1,1]:
		v.box(n,c+Vector3(side*5,.6,-8),Vector3(1.6,.6,1.6),PIER)
		v.box(n,c+Vector3(side*5,1.1,-8),Vector3(1.8,.4,1.8),GOLD)
	return keep_out
