extends Node3D
const BUG = preload("insect.gd")
const GEO = preload("res://game/zone_geometry.gd")
const TRAIL = preload("res://game/firefly/trail.gd")
const CENTRE := Vector3(172,0,0)
const GOLD := Color("ffbf58")
const WOOD := Color("895054")
const BLUE := Color("205062")
var residents := {}
var title: Label3D


static func pebble(parent: Node3D, at: Vector3, radii: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var gem := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radial_segments=9
	shape.rings=5
	shape.radius=1.
	shape.height=2.
	gem.mesh=shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color=color
	mat.emission_enabled=glow
	mat.emission=color
	gem.material_override=mat
	gem.scale=radii
	gem.position=at
	parent.add_child(gem)
	return gem


static func arch(parent: Node3D, at: Vector3, text: String) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	root.position=at
	GEO.box(root,"Panels",Vector3(0,1.1,0),Vector3(1.72,2.2,.18),BLUE)
	for side in [-1,1]:
		GEO.box(root,"Frame",Vector3(side*.92,1.23,0),Vector3(.17,2.46,.34),WOOD)
		GEO.box(root,"Inlay",Vector3(side*.08,1.07,.105),Vector3(.034,2.14,.035),GOLD)
		pebble(root,Vector3(side*.24,.98,.18),Vector3.ONE*.096,GOLD,true)
		for k in 2:
			pebble(root,Vector3(side*.226,1.66+.31*k,.121),Vector3(.17+.05*k,.105+.033*k,.054),
				Color("ffac73") if k else Color("59e2ba"),true).rotation.z=side*(.62 if k else -.43)
		var truss := Node3D.new()
		root.add_child(truss)
		truss.position=Vector3(side*.56,2.75,0)
		truss.rotation.z=-.48*side
		GEO.box(truss,"Eave",Vector3.ZERO,Vector3(1.39,.15,.47),Color("309a94"))
		pebble(root,Vector3(side*.93,2.13,.24),Vector3(.094,.17,.094),GOLD,true)
	GEO.box(root,"Sign",Vector3(0,2.38,.13),Vector3(2.14,.45,.19),WOOD)
	TRAIL.sign_at(root,Vector3(0,2.37,.24),text,.0044)


func build() -> void:
	position=CENTRE
	GEO.box(self,"Foundation",Vector3(0,-.18,0),Vector3(14,.34,11),WOOD,true)
	for i in 22:
		GEO.box(self,"Plank",Vector3(0,-.015,i*.5-5.25),Vector3(14,.03,.487),Color("a8695b") if i%2 else Color("b77660"))
	for side in [-1,1]:
		for pair in [[Vector3(7.*side,1.65,0),Vector3(.16,3.5,11)],[Vector3(0,1.65,5.5*side),Vector3(14,3.5,.16)]]:
			GEO.box(self,"Wall",pair[0],pair[1],BLUE,true)
		for i in 7:
			var x := i*2.-6.
			GEO.box(self,"Pane",Vector3(x,2,5.38*side),Vector3(1.86,2.48,.06),Color("467d8a") if i%2 else Color("498697"))
			GEO.box(self,"Rail",Vector3(x,2.65,5.32*side),Vector3(2,.052,.045),GOLD)
		for i in 6:
			var z := i*1.8-4.5
			GEO.box(self,"Rib",Vector3(side*6.84,2,z),Vector3(.18,4,.16),WOOD)
			pebble(self,Vector3(side*6.72,2.52,z),Vector3(.15,.3,.15),GOLD,true)
		var beam := Node3D.new()
		add_child(beam)
		beam.position=Vector3(side*3.45,4.48,0)
		beam.rotation.z=-.32*side
		for i in 6: GEO.box(beam,"Rafter",Vector3(0,0,i*1.8-4.5),Vector3(7.44,.18,.14),WOOD)
		GEO.box(beam,"Canopy",Vector3(0,.12,0),Vector3(7.44,.07,11),Color("31657a"))
		for i in 10:
			var at := Vector3(side*(4.75+.42*cos(i)),0,.9*i-4.24)
			pebble(self,at,Vector3(1.48,.35,.72),Color("33786b"))
			for j in 3:
				var leaf := pebble(self,at+Vector3(.42*(j-1),.41,0),Vector3(.23,.6,.22),Color("49a288"))
				leaf.rotation.z=(1-j)*.52
			var flower := at+Vector3(0,1.,0)
			var petals := Color("ffc66b") if i%2 else Color("ff94c2")
			for j in 5:
				var ray := Vector3(0,.17,0).rotated(Vector3.RIGHT,j*TAU*.2)
				var petal := pebble(self,flower+ray,Vector3(.096,.148,.113),petals)
				petal.rotation.x=j*TAU*.2
			pebble(self,flower-Vector3.RIGHT*side*.112,Vector3.ONE*.105,Color("fff1a9"),true)
		for i in 3:
			var h := Vector3(side*(1.8+i),3.35+.42*cos(i),-2.2+1.3*i)
			var drop := 5.45-absf(h.x)*.32-h.y
			GEO.box(self,"Chain",h+Vector3.UP*drop*.5,Vector3(.022,drop,.022),GOLD)
			pebble(self,h,Vector3(.156,.256,.156),Color("ffde8b"),true)
			for direction in [-1,1]:
				pebble(self,h+Vector3.UP*direction*.205,Vector3(.144,.073,.144),WOOD)
	arch(self,Vector3(0,0,-5.12),"Back to Woods")
	title=TRAIL.sign_at(self,Vector3(0,3.63,-4.9),"",.007)
	var light := OmniLight3D.new()
	light.position=Vector3(0,3,0)
	light.omni_range=11
	light.light_energy=1.16
	light.light_color=Color("ffefc8")
	add_child(light)


func update(data: Dictionary) -> void:
	title.text=data.owner+"   •   "+str(data.residents.size())+(" resident" if data.residents.size()==1 else " residents")
	var keep := {}
	for item in data.residents:
		keep[item.id]=true
		if residents.has(item.id): continue
		var bug := BUG.new()
		add_child(bug)
		bug.form(item)
		bug.scale=Vector3.ONE*1.32
		residents[item.id]=bug
	for key in residents.keys():
		if not keep.has(key):
			residents[key].queue_free()
			residents.erase(key)


func wander(time: float, dt: float) -> void:
	for bug in residents.values():
		var k := int(bug.data.seed)
		var a := (time*(2+k%5)/600.+k%257/257.)*TAU
		var radius := 1.67+float(k%28)*.065
		var y := 1.62+.6*sin(a*3.) if bug.kind==2 else .2
		bug.position=Vector3(radius*sin(a),y,-1.49+1.78*cos(a*2.+.1*(k%16)))
		bug.rotation.y=atan2(radius*cos(a),-3.56*sin(a*2.+.1*(k%16)))
		bug.animate(dt,0.,.4 if bug.kind==2 else 0.,sin(a*4.)>.74)
