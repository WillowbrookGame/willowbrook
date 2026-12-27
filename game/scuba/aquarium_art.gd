extends "res://game/scuba/reef_mesh.gd"
## One colored mesh for the cabinet and planted bed. A second holds the haul.
const NAVY := Color("#0b2f47")
const BRASS := Color("#efad51")
const LIGHT := Color("#ffe49a")
const JADE := Color("#126871")
var _rng := RandomNumberGenerator.new()

func _init() -> void:
	super()
	_rng.seed=4267

func _branch(p: Vector3,angle: float,length: float,c: Color,depth: int) -> void:
	var end := p+Vector3(sin(angle),cos(angle),_rng.randf_range(-.18,.18))*length
	_stem(p,end,length*.145,length*.09,c,6)
	if depth==0: return
	for signum: float in [-1.0,1.0]:
		_branch(end,angle*.68+signum*_rng.randf_range(.33,.9),length*.68,c.lightened(.13),depth-1)

func frame() -> ArrayMesh:
	# Mahogany plinth with inlaid teak boards and a rolled brass lip.
	_box(Vector3(0,.26,0),Vector3(4.06,.5,1.07),NAVY)
	for i in 17:
		_box(Vector3((i-8)*.231,.26,.539),Vector3(.218,.34,.014),JADE.lightened(.05*(i%2)))
	for x: float in [-1.98,1.98]:
		_box(Vector3(x,1.41,0),Vector3(.11,1.86,1.08),NAVY)
		_box(Vector3(x,1.41,.548),Vector3(.034,1.81,.024),BRASS)
		for y: float in [.49,2.34]:
			_stem(Vector3(x,y,.54),Vector3(x,y,.60),.052,.038,LIGHT)
	for y: float in [.06,.49,2.34]:
		_box(Vector3(0,y,0),Vector3(4.15,.124,1.14),NAVY)
		_box(Vector3(0,y+.053,0),Vector3(4.16,.031,1.15),BRASS)
	_box(Vector3(0,2.255,0),Vector3(3.87,.026,.96),Color("#acfcec"))
	_box(Vector3(0,.625,0),Vector3(3.86,.15,1.016),Color("#edc184"))
	_box(Vector3(0,.69,0),Vector3(3.86,.03,1.02),Color("#ffdf9e"))
	_box(Vector3(0,.26,.56),Vector3(2.09,.275,.04),BRASS)
	_box(Vector3(0,.26,.586),Vector3(2.04,.229,.022),NAVY)
	for i in 116:
		var p := Vector3(_rng.randf_range(-1.87,1.87),.697,_rng.randf_range(-.42,.43))
		var r := _rng.randf_range(.013,.062)
		_stem(p,p+Vector3.UP*r*.52,r,r*.65,[Color("#ab694a"),Color("#fff2c6"),Color("#8f6a68")][i%3],6)
	for i in 7:
		var x: float = [-1.69,-1.42,-.94,-.51,.41,1.2,1.68][i]
		var p := Vector3(x,.695,-.33)
		var h: float = [.35,.16,.11,.13,.1,.2,.32][i]
		var c: Color = [Color("#fe655a"),Color("#f6993e"),Color("#24bca1"),Color("#c25bb5")][i%4]
		_stem(p,p+Vector3.UP*h*.65,.25,.145,Color("#346284"),7)
		_branch(p+Vector3.UP*h*.44,_rng.randf_range(-.22,.22),h,c,3)
	for side: float in [-1.0,1.0]:
		for i in 7:
			var p := Vector3(side*(1.85-i*.048),.69,-.22+i*.075)
			var h := _rng.randf_range(.19,.76)*(1-i*.09)
			var knee := p+Vector3(-side*.056,h*.55,.018)
			var c := Color("#2bb99c").lightened(i*.027)
			_stem(p,knee,.02,.048,c,5)
			_stem(knee,p+Vector3(side*.037,h,.044),.048,.004,c.lightened(.18),5)
	return _mesh()

func starter(id: int) -> ArrayMesh:
	match id:
		0:
			_branch(Vector3.ZERO,0,.225,Color("#ff756b"),3)
		1:
			for j in 9:
				var p:=Vector3(0,.294,-.05).rotated(Vector3.BACK,(j-4)*.29)
				_stem(Vector3.ZERO,p,.025,.057,Color("#ff957c") if j%2 else Color("#ffceb1"),7)
			_stem(Vector3(0,.08,.064),Vector3(0,.175,.064),.099,.092,Color("#fff4ee"),12)
			_stem(Vector3(0,.175,.064),Vector3(0,.204,.064),.092,.05,LIGHT,12)
		2:
			var center:=Vector3.UP*.168
			for j in 5:
				var arm:=Vector3.UP.rotated(Vector3.BACK,TAU*j/5)
				_stem(center,center+arm*.24,.094,.016,Color("#ff853c"),6)
				_stem(center+arm*.12,center+arm*.12+Vector3.BACK*.05,.022,.016,LIGHT,6)
	return _mesh()

func salvage(done: int,single: int=-1) -> ArrayMesh:
	for i in mini(5,done):
		if single>=0 and single!=i: continue
		var p := Vector3((i-2)*.69,.72,.25) if single<0 else Vector3.ZERO
		var c := BRASS if done<10+i+1 else LIGHT
		var u := Vector3.UP
		var f := Vector3.BACK
		match i:
			0: # Admiralty anchor
				p+=u*.09
				_stem(p,p+u*.38,.032,.024,c)
				_hoop(p+u*.417,.049,.012,LIGHT)
				_stem(p+Vector3(-.135,.28,0),p+Vector3(.135,.28,0),.019,.019,LIGHT)
				for side: float in [-1.0,1.0]:
					var a := p+Vector3(.16*side,.08,0)
					_stem(p-u*.035,a,.025,.025,c)
					_stem(a,p+Vector3(.177*side,.18,0),.055,0,LIGHT,4)
			1: # Ship's bell
				_stem(p,p+u*.126,.028,.019,c)
				_stem(p+u*.058,p+u*.14,.2,.134,c,16)
				_stem(p+u*.06,p+u*.084,.2,.2,LIGHT,16)
				_stem(p+u*.14,p+u*.308,.134,.088,c,16)
				_hoop(p+u*.346,.043,.013,LIGHT)
			2: # Three-bladed propeller on a stand
				_stem(p,p+u*.25,.047,.022,NAVY)
				p+=u*.236
				for j in 3:
					var blade := Vector3(sin(j*TAU/3),cos(j*TAU/3),0)
					_stem(p,p+blade*.165,.018,.069,c)
					_stem(p+blade*.165,p+blade*.223,.069,.023,LIGHT)
				_stem(p-f*.05,p+f*.082,.073,.049,Color("#f75942"),12)
				_stem(p+f*.08,p+f*.1,.023,.021,LIGHT)
			3: # Helm
				p+=u*.217
				_hoop(p,.163,.022,c)
				for j in 8:
					var v := Vector3(cos(j*PI/4),sin(j*PI/4),0)
					_stem(p,p+v*.219,.012,.015,LIGHT)
				_stem(p-f*.043,p+f*.043,.051,.042,c)
			4:
				for j in 5:
					var a := p+Vector3((j-2)*.06,0,0)
					var v := Vector3((j-2)*.063,.34-absf(j-2)*.069,0)
					var tint := Color("#20b9f6") if j%2 else Color("#b692fa")
					_stem(a,a+v,.054,.059,tint,5)
					_stem(a+v,a+v*1.34,.059,0,tint.lightened(.4),5)
	return _mesh()
