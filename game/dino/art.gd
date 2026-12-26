extends "res://game/dino/kit.gd"
const Kit := preload("res://game/dino/kit.gd")

class Creature extends Node3D:
	var head: MeshInstance3D
	var tail: MeshInstance3D
	var feet := []
	var wings := []
	var chest: MeshInstance3D
	var id: int
	var phase := 0.
	var walk := false
	var mood := 0.
	var fly := false
	var clock := 0.
	var age := 1.
	func _init(parent: Node,species: int,p: Vector3,size: float,yaw: float,young:=false):
		id = species
		parent.add_child(self)
		position = p
		scale = Vector3.ONE*size
		rotation.y = yaw
		age = .7 if young else 1.
		phase = id*4.71+p.x*1.3
		fly = id in [7,10,13]
		chest = Kit.part(self,"Body%d"%id)
		chest.scale = Vector3.ONE*age
		head = Kit.part(chest,"Head%d"%id,Vector3(0,.14,.62),0,1.22 if young else 1.)
		tail = Kit.part(chest,"Tail%d"%id,Vector3(0,.06,-.77))
		for s in [-1,1]:
			if fly:
				var wing := Kit.part(chest,"Wing%d"%id,Vector3(.3*s,.09,0))
				wing.scale.x = s
				wings.append(wing)
			for k in 2:
				var small := k==1 and id in [2,6,7,8,9,10,13]
				var leg := Kit.part(chest,"Leg%d"%id,Vector3(s*.49,-.04,-.46+k*.93),0,.49 if small else 1.)
				feet.append(leg)
		Kit.shadow(self,1.58*age,2.08*age)
		pose(0.)
	func pose(dt: float) -> void:
		clock += dt
		mood = maxf(0.,mood-dt)
		var t := clock+phase
		var step := t*(8.3 if walk else 2.27)
		var hop := sin(clampf(mood,0.,1.)*PI)
		chest.position.y = age*(1.117+absf(sin(step))*(.12 if walk else .035)+hop*.41)
		if fly:chest.position.y += .81+.25*sin(3.*t)
		chest.rotation.z = .044*sin(step)
		head.rotation = Vector3(.12*sin(t*2.4)-hop*.46,.32*sin(t*1.67),.105*cos(t*2.3))
		tail.rotation = Vector3(.17*sin(2.4*t),.48*sin(t*2.9),0)
		for i in feet.size():
			var a := step+(PI if i==1 or i==2 else 0.)
			feet[i].rotation.x = .58*sin(a) if walk else .05*cos(a)
			if fly:feet[i].rotation.x = .83
		for i in wings.size():wings[i].rotation.z = (1 if i else -1)*(.22+.67*sin(t*6.7))
	func _process(dt: float) -> void:
		if is_visible_in_tree():pose(dt)

class Jeep extends Node3D:
	var body: MeshInstance3D
	var wheels := []
	var seats := []
	var tire := 0.
	var shade_node: MeshInstance3D
	func _init(parent: Node,crew: Array):
		parent.add_child(self)
		body = Kit.part(self,"Jeep%d"%int(crew[0].paint))
		shade_node = Kit.shadow(self,2.02,2.89)
		for side in [-1,1]:
			for z in [-1.18,1.18]:
				wheels.append(Kit.part(body,"Wheel",Vector3(1.18*side,.536,z)))
		for i in crew.size():
			var row: Dictionary = crew[i]
			var style := Catalog.WARDROBE.expanded(row.get("style","-----"))
			var avatar := Catalog.instantiate_player(row.character,Catalog.Activity.LAND,style.left(2)+"00"+style.substr(4))
			body.add_child(avatar)
			avatar.position = Vector3(-.51 if i%2==0 else .51,1.24,.05 if i<2 else 1.01)
			avatar.rotation.y = PI
			avatar.scale = Vector3.ONE*2.38
			var player := Catalog.animator(avatar)
			player.play("sit")
			player.advance(.35)
			seats.append(avatar)
	func ride(dt: float,t: float,r,held: Array) -> void:
		var jump := 1.-float(r.air)/27.
		var lift := sin(jump*PI)
		var lean := float(r.dx)/46.
		tire = fposmod(tire+dt*r.v*.375,TAU)
		for i in 4:
			wheels[i].rotation = Vector3(-tire,-.37*lean if not i%2 else 0.,0)
		for i in seats.size():seats[i].visible = i>=held.size() or held[i]>=0
		body.position.y = 3.76*lift+.054*absf(sin(t*11.))+.023*sin(25*t)
		body.rotation = Vector3(.34*sin(jump*TAU)+.013*cos(t*16.),-lean*(.45 if r.slide else .18),-.116*lean+sin(t*32.)*.015*r.hit)
		shade_node.visible = lift<.74
