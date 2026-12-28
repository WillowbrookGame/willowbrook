extends RefCounted
## The shell and walls stay solid while furniture streams independently.
const Fleet := preload("res://game/rapids/fleet.gd")
const Paint := preload("res://game/snowbell/shapes.gd")
const Trail := preload("res://game/firefly/trail.gd")
const DARK := Color("603447")
const CEDAR := Color("be6039")
const CREAM := Color("ffe4a4")
const TEAL := Color("118582")

static func wall(m: Paint,parent: Node3D,p: Vector3,size: Vector3) -> void:
	Trail.solid(parent,p,size)
	for i in 11:
		var row := size
		row.y = .312
		m.box(Vector3(p.x,.16+i*.32,p.z),row,CEDAR if i%2 else Color("d37a44"))

static func shell(parent: Node3D,shop: bool) -> void:
	var cedar := Fleet.prop(parent,"Lodge")
	cedar.mesh = load("res://game/firefly/river_valley/cedar.res")
	var m := Paint.new()
	wall(m,parent,Vector3(0,1.75,-5.19),Vector3(8,3.5,.24))
	for sign_x in [-1,1]:
		var side := float(sign_x)
		wall(m,parent,Vector3(side*3.91,1.75,-2.61),Vector3(.24,3.5,5.2))
		wall(m,parent,Vector3(side*2.68,1.75,0),Vector3(2.66,3.5,.25))
		Trail.solid(parent,Vector3(side*2.5,.8,1.8),Vector3(2.65,1.6,.25))
		Fleet.prop(parent,"Lamp",Vector3(side*3.77,2.38,1.97),0,.48)
		m.box(Vector3(side*1.38,1.7,0),Vector3(.19,3.4,.44),DARK)
	m.box(Vector3(0,3.52,-2.5),Vector3(8,.18,5.4),DARK)
	m.box(Vector3(0,3.22,.01),Vector3(3,.6,.33),DARK)
	m.box(Vector3(0,3.04,.02),Vector3(3.1,.13,.43),CREAM)
	m.box(Vector3(0,.009,-2.54),Vector3(8,.04,5.1),DARK)
	for i in 17:
		m.box(Vector3(.46*(i-8),.038,-2.54),Vector3(.445,.042,5.07),Color("df9455") if i%2 else Color("ebaa69"))
	m.put(parent,"Timber")
	Fleet.label(parent,Vector3(0,3.61,2.32),"RAFT SHOP" if shop else "RIVER LODGE",.55)

static func furnish(parent: Node3D,shop: bool) -> void:
	var m := Paint.new()
	var trim := Color("f65834") if shop else TEAL
	m.box(Vector3(0,.07,-1.7),Vector3(4,.018,2.74),trim)
	for i in [-1,1]:
		m.box(Vector3(0,.084,-1.7+i*1.13),Vector3(3.99,.012,.12),CREAM)
		m.box(Vector3(i*3.45,.51,-2.74),Vector3(.64,1.,3.32),DARK)
		Trail.solid(parent,Vector3(i*3.45,.53,-2.74),Vector3(.75,1.1,3.32))
		for y in [1.,1.84]:
			m.box(Vector3(i*3.48,y,-2.74),Vector3(.77,.13,3.34),CREAM)
		for j in 3:
			if shop:
				Fleet.prop(parent,"Hat%d"%j,Vector3(i*3.4,1.21,-1.6-j),-i*.96,1.15)
				Fleet.prop(parent,"Supply",Vector3(i*3.44,1.96,-1.62-j),i*.45,.42)
			else:
				Fleet.prop(parent,"Planter%d"%j,Vector3(i*3.44,1.91,-1.6-j),-i*1.57,.59)
				for k in 6:
					m.box(Vector3(i*3.42,1.31,-1.24-j-.15*k),Vector3(.42,.39+.05*((j+k)%4),.13),[TEAL,Paint.GOLD,DARK,Paint.RED][(j+k)%4])
		m.bar(Vector3(i*2.26,3.53,-2.5),Vector3(i*2.26,2.84,-2.5),.06,DARK)
		Fleet.prop(parent,"Lamp",Vector3(i*2.26,2.43,-2.5),0,.58)
		Fleet.prop(parent,"Bromeliad",Vector3(i*2.38,.06,-.78),0,.76)
		m.box(Vector3(i*2.39,2.03,-5.02),Vector3(1.62,1.72,.14),DARK)
		for k in 4:
			m.box(Vector3(i*2.39+(k%2-.5)*.73,2.03+(int(k/2)-.5)*.76,-4.93),Vector3(.61,.65,.08),Color("ffde72"))
	m.box(Vector3(0,.53,-3.67),Vector3(4.87,1,.89),trim)
	m.box(Vector3(0,1.08,-3.67),Vector3(5.12,.15,1.04),CREAM)
	Trail.solid(parent,Vector3(0,.58,-3.67),Vector3(5.12,1.16,1.04))
	m.box(Vector3(0,2.64,-4.96),Vector3(3.15,.72,.16),Paint.INK)
	Fleet.label(parent,Vector3(0,2.64,-4.86),"OUTFITTERS" if shop else "FIELD GUIDE",.37)
	if shop:
		Fleet.prop(parent,"Raft1",Vector3(0,1.18,-3.69),-.39,.38)
	else:
		var guide := Fleet.friend(parent,-1,Vector3(.74,1.16,-3.62),.97)
		Fleet.jacket(guide)
		for i in 3: m.box(Vector3(-1.05,1.21+i*.125,-3.61),Vector3(.79,.115,.51),[TEAL,Paint.GOLD,Paint.RED][i],Basis(Vector3.UP,.16*i))
	m.put(parent,"Fittings")

static func overlook(parent: Node3D) -> void:
	var m := Paint.new()
	for i in 13:
		m.box(Vector3(0,.01,i*.42),Vector3(6,.14,.406),Color("df965d") if i%2 else CEDAR)
	for x in [-2.84,0.,2.84]:
		for z in [0.,2.5,5.]:
			if x==0 and z>0: continue
			m.box(Vector3(x,0,z),Vector3(.22,2.4,.22),DARK)
			if x!=0: Fleet.prop(parent,"Lamp",Vector3(x,1.16,z),0,.61)
	for x in [-2.84,2.84]:
		m.box(Vector3(x,.88,2.5),Vector3(.14,.14,5),CREAM)
		Trail.solid(parent,Vector3(x,.5,2.5),Vector3(.19,1,5))
	m.box(Vector3(0,.88,0),Vector3(5.8,.14,.14),CREAM)
	Trail.solid(parent,Vector3(0,.5,0),Vector3(6,1,.2))
	Trail.solid(parent,Vector3(0,-.08,2.5),Vector3(6,.24,5.5))
	m.put(parent,"Lookout")
