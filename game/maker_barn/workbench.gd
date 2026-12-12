extends Node3D
const Shapes := preload("res://game/maker_barn/shapes.gd")
const Run := preload("res://game/maker_barn/run.gd")
const INK := Color("183543")
const TEAL := Color("246268")
const CREAM := Color("fff2cb")
const OAK := Color("b3673c")
const HONEY := Color("f1af64")
const DARK := Color("75412e")
const GOLD := Color("ffba25")
const RED := Color("ed5b42")
const MINT := Color("57da9b")
const SKY := Color("39b8e3")
const VIOLET := Color("a67ce9")
const TOOLS := [Run.STRAIGHT,Run.TURN,Run.RAMP,Run.REMOVE]
const BUTTON_Z := [-1.07,-.16,.68,1.59]
const TOOL_Z := 1.692
const PANEL_X := 2.382
const OFFSET := Vector3(-.46,1.04,-.32)
var _track: MeshInstance3D
var _hover: MeshInstance3D
var _selection: MeshInstance3D
var _ball: Node3D
var _status: Label3D
var _buttons: Array[Label3D] = []
var _flag: Node3D
var _sparkles: Array[MeshInstance3D] = []
var _last_slot := -1
var _last_piece := -1

func build() -> void:
	position = OFFSET
	var g := Shapes.new()
	for x: float in [-1.59,2.53]:
		for z: float in [-1.47,1.71]:
			g.box(Vector3(x,-.52,z),Vector3(.23,.95,.23),OAK)
			g.box(Vector3(x,-.82,z),Vector3(.28,.2,.28),TEAL)
			g.box(Vector3(x,-.23,z),Vector3(.29,.22,.29),DARK)
		g.box(Vector3(x,-.68,.12),Vector3(.18,.15,3.28),HONEY)
		g.box(Vector3(x,-.29,.12),Vector3(.21,.32,3.95),TEAL)
	g.box(Vector3(.46,-.68,.12),Vector3(4.12,.16,.16),OAK)
	g.plate(Vector3(.46,-.22,.1),Vector3(4.76,.29,3.94),.18,TEAL)
	g.plate(Vector3(.46,-.115,.1),Vector3(4.89,.16,4.04),.14,DARK)
	g.plate(Vector3(.46,-.053,.1),Vector3(4.86,.095,4.02),.13,HONEY)
	for i in 13:
		g.box(Vector3(.46,-.002,-1.69+.3*i),Vector3(4.74,.004,.007),OAK)
	g.plate(Vector3(0,.004,0),Vector3(3.63,.03,2.63),.066,DARK)
	g.plate(Vector3(0,.018,0),Vector3(3.572,.024,2.572),.047,INK)
	for i in Run.FINISH+1:
		var p := Run.center(i)
		var color := Color("367773") if i%2 else Color("397f78")
		g.plate(p+Vector3.UP*.03,Vector3(.484,.018,.484),.029,color)
		g.post(p+Vector3.UP*.04,.036,.005,Color("71a499"),-1,8)
		for k: int in [-1,1]:
			g.post(p+Vector3(.19*k,.04,.19),.016,.006,Color("24555c"),-1,8)
	g.plate(Vector3(0,.055,-1.572),Vector3(3.61,.12,.43),.076,TEAL)
	g.plate(Vector3(0,.115,-1.572),Vector3(3.5,.02,.354),.046,INK)
	_status = Shapes.lettering(self,"",Vector3(0,.132,-1.572),.147,true)
	# Tool wells contain real samples of the mounted rails.
	for i in 4:
		var x := tool_x(i)
		g.plate(Vector3(x,.029,TOOL_Z),Vector3(.837,.067,.66),.071,DARK)
		g.plate(Vector3(x,.067,TOOL_Z),Vector3(.805,.049,.621),.064,INK)
		var p := Vector3(x,.16,TOOL_Z-.087)
		if i == 3:
			for s: int in [-1,1]:
				g.box(p,Vector3(.4,.065,.091),RED,Basis(Vector3.UP,PI*.25*s))
		else:
			var sample := Run.line(17,2,3 if i==1 else 0,.14 if i==2 else 0.0,0.0)
			for n in sample.size(): sample[n] = sample[n].rotated(Vector3.UP,-.37 if i==2 else 0.0)*.82 + p + (Vector3(.1,0,.067) if i==1 else Vector3.ZERO)
			_rail(g,sample,TOOLS[i],false)
		Shapes.lettering(self,["Straight","Turn","Ramp","Remove"][i],Vector3(x,.1,TOOL_Z+.184),.141,true)
	g.plate(Vector3(PANEL_X,.034,.128),Vector3(1.0,.076,3.83),.103,TEAL)
	for i in 4:
		var p := Vector3(PANEL_X,.091,BUTTON_Z[i])
		var tint: Color = [MINT,SKY,GOLD,CREAM][i]
		if i == 0:
			g.post(p,.421,.094,INK,-1,32)
			g.post(p+Vector3.UP*.077,.364,.14,Color("158556"),.352,32)
			g.post(p+Vector3.UP*.152,.358,.027,tint,.315,32)
		else:
			g.plate(p,Vector3(.88,.081,.62),.093,INK)
			g.plate(p+Vector3.UP*.065,Vector3(.791,.076,.535),.075,tint)
		var label := Shapes.lettering(self,["GO","Reset","Clear","Leave"][i],p+Vector3.UP*(.173 if i==0 else .11),.224 if i==0 else .162,true,INK)
		_buttons.append(label)
	for x: float in [-1.58,2.5]:
		g.post(Vector3(x,-.25,2.08),.061,.046,GOLD,-1,10,Vector3.BACK)
	g.finish(self,"Bench")
	Shapes.lettering(self,"MARBLE  RUN",Vector3(.46,-.245,2.085),.225)
	Shapes.solid(self,Vector3(.46,-.471,.1),Vector3(4.84,.99,4.01))
	g = Shapes.new()
	g.plate(Vector3(0,.046,0),Vector3(.882,.026,.711),.079,GOLD)
	g.plate(Vector3(0,.073,.315),Vector3(.44,.036,.045),.01,GOLD)
	_selection = g.finish(self,"Selected")
	_ball = Node3D.new()
	_ball.name = "Marble"
	add_child(_ball)
	var sphere := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = Run.RADIUS
	mesh.height = Run.RADIUS*2
	sphere.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("ff354c")
	mat.roughness = .17
	mat.emission_enabled = true
	mat.emission = Color("7d0b1c")
	sphere.material_override = mat
	_ball.add_child(sphere)
	g = Shapes.new()
	g.post(Vector3.ZERO,Run.RADIUS+.001,.023,CREAM,-1,28,Vector3.RIGHT)
	g.post(Vector3.ZERO,Run.RADIUS+.002,.011,GOLD,-1,28,Vector3.RIGHT)
	g.finish(_ball,"Stripe")
	_flag = Node3D.new()
	add_child(_flag)
	g = Shapes.new()
	g.post(Vector3(.164,.116,-.145),.012,.44,CREAM)
	for j in 12:
		g.box(Vector3(.143-(j%4)*.044,.313-floori(j/4.0)*.045,-.145),Vector3(.044,.045,.012),INK if (j+floori(j/4.0))%2 else CREAM)
	g.finish(_flag,"Finish")
	for i in 18:
		g = Shapes.new()
		g.box(Vector3.ZERO,Vector3(.047,.015,.077),[GOLD,RED,SKY,MINT,CREAM][i%5])
		var fleck := g.finish(self,"Confetti")
		fleck.hide()
		_sparkles.append(fleck)

static func tool_x(index: int) -> float:
	return (index - 1.5)*.89

func select_tool(tool: int) -> void:
	_selection.position = Vector3(tool_x(TOOLS.find(tool)),0,TOOL_Z)

func _rail(g: RefCounted, path: PackedVector3Array, part: int, feet := true) -> void:
	var color := SKY if part < Run.TURN else (VIOLET if part < Run.RAMP else GOLD)
	var dark := color.darkened(.38)
	if feet:
		var mid := path[path.size()/2]
		g.post(Vector3(mid.x,.053,mid.z),.124,.037,INK,.11,10)
		g.post(Vector3(mid.x,mid.y*.5,mid.z),.061,mid.y-.081,HONEY,.056,10)
		g.post(mid-Vector3.UP*.087,.067,.027,OAK,.078,10)
	var prev := PackedVector3Array()
	# A shallow channel, raised lips, inset running surface and a dark underside.
	for i in path.size():
		var tangent := path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
		var side := tangent.cross(Vector3.UP).normalized()
		var section := PackedVector3Array()
		for xy: Vector2 in [Vector2(-.155,-.043),Vector2(-.155,.074),Vector2(-.117,.074),Vector2(-.10,.004),Vector2(-.08,0),Vector2(.08,0),Vector2(.10,.004),Vector2(.117,.074),Vector2(.155,.074),Vector2(.155,-.043)]:
			section.append(path[i]+side*xy.x+Vector3.UP*xy.y)
		if i > 0:
			for j in section.size():
				var k := (j+1)%section.size()
				var tint := color.lightened(.55) if j == 4 else (dark if j in [0,8,9] else color)
				if j in [1,7] and i == 1: tint = CREAM
				g.face(prev[j],prev[k],section[k],section[j],tint)
		if i == 0 or i == path.size()-1:
			for pair: Vector2i in [Vector2i(1,2),Vector2i(2,3),Vector2i(3,6),Vector2i(6,7),Vector2i(7,8)]:
				var a := section[pair.x]
				var b := section[pair.y]
				var c := Vector3(b.x,path[i].y-.043,b.z)
				var d := Vector3(a.x,path[i].y-.043,a.z)
				if i == 0: g.face(a,b,c,d,dark)
				else: g.face(d,c,b,a,dark)
		prev = section

func lay_out(run: RefCounted, changed := -1) -> void:
	if _track: _track.queue_free()
	var g := Shapes.new()
	for slot: int in run.rails:
		if slot != Run.FINISH and slot != changed: _rail(g,run.rails[slot],run.cells[slot])
	var start := Run.center(0)+Vector3.UP*Run.TOP
	g.box(start+Vector3(-.19,.032,0),Vector3(.071,.15,.324),MINT)
	for i in 3:
		g.box(start+Vector3(-.21,-.08-i*.091,0),Vector3(.021,.048,.126),GOLD)
	var cup: Vector3 = run.rails[Run.FINISH][0]
	g.post(Vector3(cup.x,cup.y*.5,cup.z),.115,cup.y-.048,OAK,.086)
	g.post(cup-Vector3.UP*.056,.14,.082,GOLD,.2,24)
	g.post(cup-Vector3.UP*.018,.142,.012,INK,-1,24)
	g.post(cup-Vector3.UP*.009,.108,.013,TEAL,-1,24)
	_flag.position = cup
	_track = g.finish(self,"Track")
	if changed > 0 and run.cells[changed] != 0:
		var part := Shapes.new()
		_rail(part,run.rails[changed],run.cells[changed])
		var snap := part.finish(_track,"NewPiece")
		snap.position.y = .13
		snap.create_tween().tween_property(snap,"position:y",0.0,.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	hover(-1,0)

func hover(slot: int, piece: int) -> void:
	if slot == _last_slot and piece == _last_piece: return
	_last_slot = slot
	_last_piece = piece
	if _hover:
		_hover.queue_free()
		_hover = null
	if slot <= 0 or slot >= Run.FINISH: return
	var g := Shapes.new()
	var p := Run.center(slot)
	for i: int in [-1,1]:
		for j: int in [-1,1]:
			var corner := p+Vector3(i*.211,.054,j*.211)
			g.box(corner-Vector3(i*.046,0,0),Vector3(.132,.026,.04),GOLD)
			g.box(corner-Vector3(0,0,j*.046),Vector3(.04,.026,.132),GOLD)
	if piece > 0:
		var ends := Run.ports(piece)
		_rail(g,Run.line(slot,ends[0],ends[1],.106,.106),piece,false)
	_hover = g.finish(self,"Target")

func readout(message: String, clear_caption: String, rolling: bool) -> void:
	_status.text = message
	_buttons[0].text = "•••" if rolling else "GO"
	_buttons[2].text = clear_caption

func animate(run: RefCounted, age: float) -> void:
	var point: Vector3 = run.ball_at(age)
	var delta := point - _ball.position
	if age > 0.0 and delta.length_squared() > .00000001:
		var spin := Vector3.UP.cross(delta)
		if not spin.is_zero_approx(): _ball.rotate(spin.normalized(),spin.length()/Run.RADIUS)
	_ball.position = point
	var t: float = age - run.end_time
	for i in _sparkles.size():
		var fleck := _sparkles[i]
		fleck.visible = run.won and t >= 0 and t < 1.1
		if fleck.visible:
			var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4)
			fleck.position = _flag.position+dir*t*(.52+.18*(i%4))+Vector3.UP*t*(2.4+.24*(i%5)-3.3*t)
			fleck.rotation = Vector3(t*7+i,t*6,t*4)
			fleck.scale = Vector3.ONE*minf(1,(1.1-t)*4)
