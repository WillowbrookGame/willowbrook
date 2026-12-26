extends RefCounted
## Every entry belongs to one of the three loaded sections. These meshes use
## the same transforms as the contact tests, without per-obstacle physics nodes.
const Paint := preload("res://game/snowbell/shapes.gd")
const Works := preload("res://game/balloon_climb/works.gd")
const GOLD := Color("#ffbd28")
const MINT := Color("#46ffca")
const INK := Color("#20294d")
const WHITE := Color("#fffae4")
var objects := {}

func build(group: Node3D,batch: Paint,i: int,kind: String,p: Vector3,level: int,side: int,parts: Works,region: int,depth: float) -> void:
	if kind not in ["gate","pendulum","rotor","wind","belt"]: return
	var origin := p
	var node: MeshInstance3D
	match kind:
		"gate":
			node = parts.attach(group,"Gate")
			for d in [-1,1]:
				var lane := p+Vector3(1.6*d,.034,0)
				batch.box(lane,Vector3(1.15,.014,2.45),MINT)
				for t in [-1,1]:
					batch.bar(lane+Vector3(0,.011,-.18),lane+Vector3(.32*t,.011,.18),.073,INK)
		"pendulum":
			origin += Vector3.UP*4.65
			parts.stamp("Frame",origin)
			node = parts.attach(group,"Weight")
		"rotor":
			node = parts.attach(group,"Rotor")
		"wind":
			origin += Vector3(-side*2.6,1.13,0)
			parts.stamp("Casing",origin)
			node = parts.attach(group,"Fan")
			for j in 3:
				var a := p+Vector3((j-1)*.55*side,.045,.34)
				for k in [-1,1]:
					batch.bar(a,a+Vector3(-side*.26,0,.28*k),.082,WHITE)
		"belt":
			var m := Paint.new()
			# Rope capstans, ferry rollers and lacquered lantern spools.
			var frame: Color = {4:Color("#884225"),5:Color("#15d9eb"),9:Color("#db3240")}[region]
			for j in 4:
				var a := Vector3((j-1.5)*.6,.045,.17)
				for k in [-1,1]:
					m.bar(a,a+Vector3(-side*.28,0,.42*k),.085,WHITE)
				m.box(Vector3(a.x,.023,0),Vector3(.031,.008,1.49),INK)
			for k in [-1,1]:
				var q := p+Vector3(0,-.284,k*depth*.5)
				batch.box(q,Vector3(2.9,.267,.19),frame)
				for j in 5:
					var a := q+Vector3((j-2)*.54,0,k*.207)
					batch.ball(a,Vector3(.187,.187,.096),GOLD,7)
					batch.ball(a+Vector3.BACK*(k*.083),Vector3.ONE*.081,INK,6)
			node = m.put(group,"Rollers")
	node.position = origin
	objects[i] = {"model":node,"p":origin,"kind":kind,"level":level,"side":side}

static func angle(i: int,level: int,t: float) -> float:
	return t*TAU*(56+level)/360+i

func update(t: float) -> void:
	for i: int in objects:
		var obj: Dictionary = objects[i]
		var node: Node3D = obj.model
		var theta := angle(i,obj.level,t)
		match obj.kind:
			"gate": node.position.x = obj.p.x+(.72*sin(theta) if obj.level>=23 else 0.0)
			"pendulum": node.rotation.z = .71*sin(theta)
			"rotor": node.rotation.y = theta*obj.side
			"wind": node.rotation.z = t*obj.side*6
			"belt": node.position.x = obj.p.x+obj.side*(fposmod(t*2.3,.6)-.3)

func hit(p: Vector3) -> String:
	for i: int in objects:
		var obj: Dictionary = objects[i]
		if absf(p.z-obj.p.z)>2.75: continue
		var node: Node3D = obj.model
		var d := node.to_local(p)
		match obj.kind:
			"gate":
				if absf(d.z)<.87 and absf(d.x)<.67 and d.y<4.12 and d.y>-.4: return "gate"
			"pendulum":
				var ball := node.position-node.basis.y*4
				var nearest := p+Vector3.UP*clampf(ball.y-p.y,.3,1.25)
				if nearest.distance_squared_to(ball)<.93: return "pendulum"
			"rotor":
				if d.y<-.15 or d.y>.64: continue
				if (absf(d.z)<.4 and absf(d.x)<2.55) or (obj.level>=39 and absf(d.x)<.4 and absf(d.z)<2.55) or d.length_squared()<.48:
					return "rotor"
	return ""
