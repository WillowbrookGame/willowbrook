extends RefCounted
## Open-front carriage barn. Local +Z faces the crosswalk.
const Shapes := preload("res://game/maker_barn/shapes.gd")
const RED := Color("c44536")
const LIGHT := Color("e25b43")
const DARK := Color("96322c")
const CREAM := Color("fff0cc")
const BEAM := Color("965130")
const OAK := Color("cb8250")
const HONEY := Color("ecac63")
const INK := Color("243b42")
const TEAL := Color("206363")
const GOLD := Color("ffbf36")
const ROOF := Color("275464")
const BLUE := Color("53afd6")
const LEAF := Color("458447")
var g := Shapes.new()

func build(root: Node3D) -> void:
	# Flush floor and a short fan of pavers to the sidewalk.
	g.box(Vector3(0,.02,0),Vector3(9.2,.08,6.4),BEAM)
	for i in 23:
		g.box(Vector3((i-11)*.4,.066,0),Vector3(.392,.045,6.4),[OAK,Color("de9759"),Color("d28b51")][i%3])
	Shapes.solid(root,Vector3(0,.035,0),Vector3(9.2,.1,6.4))
	for i in 3:
		for j in 6:
			g.plate(Vector3((j-2.5)*.86,.032,3.44+.46*i),Vector3(.835,.065,.447),.04,Color("efcc94") if (i+j)%3 else Color("ffdcac"))
	# Red board and batten, with real openings in the side walls.
	g.box(Vector3(0,1.98,-3.11),Vector3(9.2,4,.16),RED)
	Shapes.solid(root,Vector3(0,2,-3.11),Vector3(9.2,4,.18))
	for i in 30:
		g.box(Vector3((i-14.5)*.305,2,-3.11),Vector3(.065,3.92,.23),DARK)
	for s: int in [-1,1]:
		var x := s*4.5
		Shapes.solid(root,Vector3(x,2,0),Vector3(.19,4,6.4))
		Shapes.solid(root,Vector3(s*3.63,2,3.03),Vector3(1.92,4,.28))
		for p: Vector2 in [Vector2(.74,1.43),Vector2(3.54,.95)]:
			g.box(Vector3(x,p.x,0),Vector3(.18,p.y,6.3),RED)
		for j: int in [-1,1]:
			g.box(Vector3(x,2.25,2.32*j),Vector3(.18,1.7,1.68),RED)
			g.box(Vector3(x,2.26,1.47*j),Vector3(.26,1.71,.11),CREAM)
			g.box(Vector3(x,2.26,.72*j),Vector3(.24,1.66,.068),CREAM)
			g.box(Vector3(x,2.26+.81*j,0),Vector3(.33,.105,3.13),CREAM)
			g.box(Vector3(x,2,3.06*j),Vector3(.32,4,.32),CREAM)
		g.box(Vector3(x,2.26,0),Vector3(.22,.08,3),CREAM)
		g.box(Vector3(x,2.26,0),Vector3(.25,1.68,.12),CREAM)
		g.box(Vector3(x,3.91,0),Vector3(.39,.32,6.64),BEAM)
		# Paired sliding doors with inset boards, diagonal bracing and rollers.
		var door := s*3.6
		g.box(Vector3(door,1.94,3.05),Vector3(1.92,3.8,.21),DARK)
		for n in 6:
			g.box(Vector3(door+(n-2.5)*.296,1.87,3.19),Vector3(.282,3.5,.13),RED if n%2 else LIGHT)
		for t: int in [-1,1]:
			g.box(Vector3(door+t*.88,1.88,3.28),Vector3(.14,3.58,.14),CREAM)
			g.box(Vector3(door,1.89+1.69*t,3.29),Vector3(1.8,.15,.13),CREAM)
			g.beam(Vector3(door+.83*t,.24,3.27),Vector3(door-.83*t,3.49,3.27),.14,.1,CREAM)
			g.box(Vector3(door+t*.55,3.64,3.38),Vector3(.095,.34,.08),INK)
			g.post(Vector3(door+t*.55,3.77,3.43),.105,.07,INK,-1,12,Vector3.BACK)
		g.box(Vector3(door-s*.66,1.55,3.41),Vector3(.1,.39,.1),INK)
		g.box(Vector3(s*2.53,1.94,3.03),Vector3(.25,3.88,.34),CREAM)
		g.beam(Vector3(s*2.54,2.94,3),Vector3(s*1.65,3.91,3),.18,.22,BEAM)
		_planter(Vector3(s*3.61,.08,3.75))
		_shelves(s)
	g.box(Vector3(0,3.76,3.32),Vector3(9.44,.095,.12),INK)
	_roof()
	_sign(root)
	_workshop(root)
	g.finish(root,"Carpentry")
	for x: float in [-1.56,1.56]:
		g = Shapes.new()
		g.post(Vector3(x,4.37,.26),.021,1.66,INK)
		g.post(Vector3(x,3.52,.26),.36,.27,TEAL,.10)
		g.post(Vector3(x,3.38,.26),.38,.06,GOLD)
		g.post(Vector3(x,3.31,.26),.10,.12,CREAM,.16)
		g.finish(root,"Pendant")
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-.75,3.35,1.45)
	lamp.omni_range = 6.6
	lamp.omni_attenuation = .84
	lamp.light_energy = 1.67
	lamp.light_color = Color("ffe3b6")
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 15
	root.add_child(lamp)

func _roof() -> void:
	for side: int in [-1,1]:
		var z := side*3.1
		for i in 32:
			var x := (i-15.5)*.29
			var h := 2.24-absf(x)*.46
			g.box(Vector3(x,3.79+h*.5,z),Vector3(.293,h+.19,.18),LIGHT if i%2 else RED)
		g.box(Vector3(0,3.93,z),Vector3(9.76,.26,.32),CREAM)
		g.box(Vector3(0,5,z),Vector3(.18,2,.34),CREAM)
		for s: int in [-1,1]:
			g.beam(Vector3(0,4,z),Vector3(s*2.26,5,z),.15,.32,CREAM)
			g.beam(Vector3(0,6.13,z*1.18),Vector3(s*5,3.83,z*1.18),.24,.22,CREAM)
		var roof_tilt := Basis(Vector3.BACK,-side*atan(.46))
		g.box(Vector3(2.49*side,5.08,0),Vector3(5.57,.22,7.32),ROOF,roof_tilt)
		for i in 15:
			g.box(Vector3(2.5*side,5.22,(i-7)*.5),Vector3(5.5,.08,.064),Color("427587"),roof_tilt)
	g.box(Vector3(0,6.28,0),Vector3(.29,.22,7.48),INK)
	g.box(Vector3(0,6.52,-.5),Vector3(1.18,1.4,1.18),CREAM)
	for i in 4:
		g.box(Vector3(0,6.4+i*.127,-.5),Vector3(.82,.075,1.21),TEAL)
		g.box(Vector3(0,6.4+i*.127,-.5),Vector3(1.21,.075,.82),TEAL)
	g.post(Vector3(0,7.48,-.5),1.23,.72,ROOF,.12,4)
	g.post(Vector3(0,7.95,-.5),.08,.54,GOLD)
	g.post(Vector3(0,8.28,-.5),.14,.19,GOLD,.09)

func _sign(root: Node3D) -> void:
	g.box(Vector3(0,4.32,3.43),Vector3(5.66,1.12,.19),BEAM)
	g.box(Vector3(0,4.32,3.54),Vector3(5.53,.99,.08),GOLD)
	g.box(Vector3(0,4.32,3.6),Vector3(5.43,.89,.09),TEAL)
	Shapes.lettering(root,"MAKER BARN",Vector3(0,4.34,3.66),.68)
	for s: int in [-1,1]:
		g.post(Vector3(2.48*s,4.33,3.66),.085,.04,GOLD,-1,12,Vector3.BACK)
	_gear(Vector3(0,5.35,3.39),.44,GOLD)
	for i in 16:
		var x := (i-7.5)*.31
		var y := 3.65-.38*(1.0-x*x/6.25)
		g.beam(Vector3(x-.16,y-x*.019,3.47),Vector3(x+.16,y+x*.019,3.47),.025,.023,INK)
		var a := Vector3(x-.135,y,3.48)
		g.face(a,a+Vector3(.135,-.32,0),a+Vector3(.27,0,0),a,[BLUE,GOLD,CREAM,LIGHT][i%4])

func _gear(at: Vector3, radius: float, color: Color) -> void:
	for i in 6:
		g.box(at,Vector3(radius*.36,radius*2.32,.086),color,Basis(Vector3.BACK,i*PI/6))
	g.post(at,radius,.11,color,-1,24,Vector3.BACK)
	g.post(at+Vector3.BACK*.066,radius*.48,.04,INK,-1,20,Vector3.BACK)
	g.post(at+Vector3.BACK*.107,radius*.26,.06,CREAM,-1,12,Vector3.BACK)

func _planter(at: Vector3) -> void:
	g.box(at+Vector3.UP*.26,Vector3(1.6,.52,.55),BEAM)
	for i in 6:
		var p := at+Vector3((i-2.5)*.248,.51,0)
		g.box(p+Vector3(0,-.25,.28),Vector3(.225,.45,.04),OAK)
		var stem := p+Vector3(0,.32+.16*sin(i*2),.035)
		g.beam(p,stem,.04,.04,LEAF)
		for s: int in [-1,1]:
			g.beam(p, p+Vector3(.14*s,.23,.02*s),.15,.14,LEAF if s==1 else Color("8abc55"))
		for n in 6:
			var petal := stem+Vector3.UP.rotated(Vector3.BACK,n*PI/3)*.082
			g.post(petal,.064,.07,GOLD if i%2 else CREAM,-1,7,Vector3.BACK)
		g.post(stem+Vector3.BACK*.06,.07,.08,Color("f27b31"),-1,10,Vector3.BACK)

func _shelves(s: int) -> void:
	var x := 3.04*s
	for j: int in [-1,1]:
		g.box(Vector3(x+1.04*j,1.5,-2.71),Vector3(.12,2.94,.653),BEAM)
	for i in 4:
		var y := .24+i*.87
		g.box(Vector3(x,y,-2.7),Vector3(2.195,.11,.71),HONEY)
		for j in 4:
			var p := Vector3(x+(j-1.5)*.47,y+.05,-2.67)
			var shade: Color = [GOLD,TEAL,LIGHT,BLUE][(i+j+s+1)%4]
			if i%2:
				g.post(p+Vector3.UP*.23,.17,.46,shade,.19)
				g.post(p+Vector3.UP*.45,.2,.049,CREAM)
				g.post(p+Vector3.UP*.2,.19,.1,CREAM)
			else:
				g.box(p+Vector3.UP*.22,Vector3(.44,.43,.46),shade)
				g.box(p+Vector3(0,.24,.233),Vector3(.18,.065,.02),INK)

func _workshop(root: Node3D) -> void:
	for s: int in [-1,1]:
		Shapes.solid(root,Vector3(s*3,1.52,-2.7),Vector3(2.22,3,.66))
		Shapes.solid(root,Vector3(s*3.6,.38,3.69),Vector3(1.65,.75,.62))
	g.box(Vector3(0,2.12,-2.88),Vector3(3.49,2.18,.17),HONEY)
	g.box(Vector3(0,2.12,-2.78),Vector3(3.32,2,.06),Color("204a50"))
	Shapes.lettering(root,"MARBLE  RUN",Vector3(0,2.68,-2.725),.35)
	Shapes.lettering(root,"Build   •   Roll   •   Repair",Vector3(0,1.47,-2.725),.19)
	var last := Vector3(-1.35,2.32,-2.72)
	for p: Vector2 in [Vector2(-.76,2.32),Vector2(-.12,2.01),Vector2(.48,2.01),Vector2(.94,1.81),Vector2(1.35,1.81)]:
		var tip := Vector3(p.x,p.y,-2.72)
		g.beam(last,tip,.058,.042,CREAM)
		last = tip
	g.post(Vector3(-.95,2.46,-2.71),.13,.08,GOLD,-1,16,Vector3.BACK)
	_gear(Vector3(.45,2.22,-2.68),.145,LIGHT)
	_gear(Vector3(.88,2.28,-2.68),.22,GOLD)
