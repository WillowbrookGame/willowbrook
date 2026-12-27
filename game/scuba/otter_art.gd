extends "res://game/scuba/deep_art.gd"
## Rounded sea otter, shell game and working dive gear. Local +Z is the face.
const FUR:=Color("#995135")
const DARK:=Color("#573144")
const HONEY:=Color("#e29757")
const BIB:=Color("#ffe3ab")
const INK:=Color("#191630")
const NAVY:=Color("#183358")
const STEEL:=Color("#7896ae")
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const PAWS:=[Color("#34f3da"),Color("#ff9167")]

func _rod(a: Vector3,b: Vector3,r: float,c: Color) -> void:
	_stem(a,b,r,r,c,6)

func _coat() -> void:
	_oval(-Y*.29,Vector3(.52,.82,.46),FUR,14)
	_oval(Vector3(0,-.24,.25),Vector3(.44,.66,.277),HONEY,14)
	_oval(Vector3(0,-.025,.284),Vector3(.417,.416,.265),BIB,14)
	# A teal neckerchief with a little brass clasp.
	_oval(Vector3(0,.20,.02),Vector3(.51,.137,.5),Color("#01bcbb"),14)
	_oval(Vector3(0,.155,.531),Vector3(.102,.105,.036),GOLD,10)
	_tri(Vector3(-.42,.16,.32),Vector3(-.68,-.14,.24),Vector3(-.36,.12,.5),MINT)
	for s in [-1,1]:
		var heel:=Vector3(.28*s,-.97,.035)
		_oval(heel,Vector3(.216,.173,.303),DARK)
		for k in 3: _oval(heel+Vector3((k-1)*.108,-.074,.222),Vector3(.072,.095,.135),HONEY,7)

func _face() -> void:
	_oval(Vector3.ZERO,Vector3(.618,.52,.54),FUR,18)
	_oval(Vector3(0,-.066,.21),Vector3(.57,.409,.403),HONEY,16)
	for s in [-1,1]:
		_oval(Vector3(.521*s,.27,-.012),Vector3(.167,.186,.138),DARK)
		_oval(Vector3(.547*s,.273,.083),Vector3(.094,.121,.062),Color("#ff9a81"))
		var eye:=Vector3(.278*s,.023,.538)
		_oval(eye,Vector3(.099,.121,.082),INK,12)
		_oval(eye+Vector3(.022,.046,.07),Vector3.ONE*.034,Color.WHITE,8)
		_oval(eye+Vector3(-.038,-.042,.067),Vector3.ONE*.014,ICE_BLUE,6)
		_oval(eye+Vector3(.111*s,-.125,-.052),Vector3(.094,.047,.041),Color("#ff9477"))
		_rod(eye+Vector3(-.038*s,.186,-.058),eye+Vector3(.055*s,.201,-.109),.022,DARK)
		_oval(Vector3(.14*s,-.157,.539),Vector3(.221,.142,.162),BIB,12)
		for j in 3:
			var p:=Vector3(.248*s,-.14-j*.046,.666)
			_rod(p,p+Vector3((.282-.036*j)*s,.063-.067*j,-.065),.009,WHITE)
		_rod(Vector3(0,-.184,.69),Vector3(.07*s,-.227,.682),.014,DARK)
		_rod(Vector3(.07*s,-.227,.682),Vector3(.14*s,-.206,.701),.014,DARK)
	_oval(Vector3(0,-.084,.689),Vector3(.109,.078,.068),INK)
	_rod(Vector3(0,-.114,.693),Vector3(0,-.19,.69),.018,DARK)
	for i in 3:
		var tip:=Vector3((i-1)*.104,.581-.033*i,.054)
		_stem(Vector3((i-1)*.132,.406,.10),tip,.099,.01,FUR,6)

const ICE_BLUE:=Color("#90edff")

func _paw(side: int) -> void:
	var s:=side*2-1
	var end:=Vector3(s*.35,-.12,.41)
	_stem(Vector3.ZERO,end,.144,.167,FUR,10)
	_oval(end,Vector3(.168,.176,.17),DARK)
	for i in 3: _oval(end+Vector3((i-1)*.091,.125,.062),Vector3(.059,.085,.067),HONEY,7)
	for j in 5:
		var d:=Y.rotated(Z,(j-2)*.34)
		var p:=end+Vector3(0,-.114,.164)
		_stem(p,p+d*.246,.02,.059,PAWS[side] if j%2 else WHITE,7)

func _tail() -> void:
	var p:=Vector3.ZERO
	for i in 6:
		var q:=Vector3(0,-.066*i,-.19*(i+1))
		_stem(p,q,.182-.025*i,.157-.025*i,FUR,9)
		p=q

func otter(piece: String) -> ArrayMesh:
	match piece:
		"body": _coat()
		"head": _face()
		"tail": _tail()
		"left": _paw(0)
		"right": _paw(1)
	return _mesh()

func gear(i: int) -> ArrayMesh:
	match i:
		0:
			_hoop(Y*.39,.098,.027,GOLD)
			_stem(-Z*.122,Z*.08,.39,.39,GOLD,24)
			_stem(Z*.08,Z*.105,.32,.32,NAVY,24)
			for j in 12:
				var d:=Y.rotated(Z,TAU*j/12)
				_rod(d*(.199 if j%3==0 else .247)+Z*.114,d*.293+Z*.114,.014,WHITE)
			var axis:=Vector3(.14,.242,0)
			for s in [-1,1]:
				_tri(Z*.126-X*.076,Z*.126+X*.076,Z*.126+axis*s,CORAL if s>0 else MINT)
			_stem(Z*.131,Z*.157,.055,.055,GOLD)
		1:
			_box(Y*-.054,Vector3(.326,.72,.29),GOLD)
			for k in 3: _box(Y*(-.173-k*.085),Vector3(.347,.039,.312),NAVY)
			_stem(Y*.107,Y*.342,.203,.317,NAVY,12)
			_stem(Y*.342,Y*.406,.326,.326,CORAL,12)
			_stem(Y*.406,Y*.427,.262,.262,WHITE,12)
			_oval(Y*.438,Vector3(.178,.08,.178),MINT)
			_box(Vector3(0,-.003,.16),Vector3(.127,.133,.047),CORAL)
		2:
			_box(Vector3.ZERO,Vector3(.896,.522,.334),Color("#13c7c4"))
			_box(X*-.337,Vector3(.196,.559,.412),NAVY)
			_box(Y*.29,Vector3(.34,.112,.274),NAVY)
			_box(Vector3(.304,.30,0),Vector3(.16,.081,.133),CORAL)
			_box(Vector3(.323,.161,.181),Vector3(.123,.081,.047),WHITE)
			_stem(Z*.14,Z*.298,.239,.239,NAVY,16)
			_stem(Z*.298,Z*.34,.21,.21,GOLD,16)
			_stem(Z*.34,Z*.36,.164,.164,INK,16)
			_oval(Vector3(-.049,.042,.37),Vector3.ONE*.054,MINT,7)
		4: # Double lens mask with a soft nose pocket and strap.
			for s in [-1,1]:
				var p: Vector3=X*s*.211
				_stem(p-Z*.135,p+Z*.069,.237,.242,NAVY,14)
				_stem(p+Z*.069,p+Z*.117,.242,.226,CORAL,14)
				_stem(p+Z*.117,p+Z*.13,.184,.184,CYAN,14)
				_rod(p+Vector3(-.102,.014,.141),p+Vector3(-.02,.11,.141),.021,WHITE)
				_box(X*s*.451,Vector3(.088,.163,.16),GOLD)
				_rod(X*s*.448,X*s*.316-Z*.32,.049,NAVY)
			_box(-Z*.32,Vector3(.66,.09,.045),NAVY)
			_oval(Vector3(0,-.122,.112),Vector3(.107,.147,.093),MINT)
		5: # Pair of ribbed fins.
			for s in [-1,1]:
				var p: Vector3=X*.189*s
				var toe:=p+Vector3(.088*s,.461,0)
				_box(p-Y*.156,Vector3(.266,.445,.08),NAVY)
				_oval(p-Y*.176+Z*.028,Vector3(.136,.224,.114),CYAN)
				_oval(p-Y*.245+Z*.101,Vector3(.092,.119,.06),INK)
				_tri(p-X*.12,toe-X*.194,toe+X*.194,CYAN)
				_tri(p-X*.12,p+X*.12,toe+X*.194,CYAN)
				for k in [-1,0,1]:
					_rod(p+X*.12*k+Z*.012,toe+X*.194*k+Z*.012,.02,MINT if k==0 else GOLD)
		6: # Flexible snorkel and bite valve.
			var elbow:=Vector3(.116,-.196,0)
			_rod(elbow,Vector3(.272,.419,0),.077,MINT)
			_stem(Vector3(.251,.338,0),Vector3(.292,.49,0),.113,.099,CORAL,10)
			_box(Vector3(.118,.058,0),Vector3(.248,.119,.15),NAVY)
			var p:=elbow
			for j in 10:
				var a:=PI*(j+1)/10
				var next:=Vector3(-.083+.199*cos(a),-.196-.189*sin(a),0)
				_rod(p,next,.079,NAVY)
				_oval(p,Vector3.ONE*.085,STEEL,7)
				p=next
			_box(p,Vector3(.263,.096,.159),GOLD)
			for s in [-1,1]: _box(p+Vector3(.091*s,.054,0),Vector3(.08,.093,.16),GOLD)
		7: # Cylinder, bands, first stage and hose.
			_stem(-Y*.38,Y*.222,.213,.213,GOLD,16)
			_oval(Y*.227,Vector3(.213,.131,.213),GOLD,16)
			_stem(Y*.32,Y*.421,.082,.082,STEEL)
			_rod(Y*.395-X*.157,Y*.395+X*.244,.045,NAVY)
			_box(Y*.395+X*.202,Vector3(.078,.144,.141),CORAL)
			for h in [-.38,-.21,.129]: _stem(Y*h,Y*(h+.072),.226,.226,NAVY,16)
			_rod(Y*.4-X*.15,Vector3(-.322,.23,0),.025,INK)
			_rod(Vector3(-.322,.23,0),Vector3(-.322,-.116,0),.025,INK)
			_stem(Vector3(-.322,-.142,0),Vector3(-.322,-.142,.1),.077,.077,MINT,12)
			_box(Z*.216,Vector3(.228,.169,.023),WHITE)
			_box(Z*.234,Vector3(.065,.123,.019),CYAN)
		8: # Dive watch, segmented band and orange bezel.
			for s in [-1,1]:
				for j in 3:
					_box(Y*s*(.273+j*.076)-Z*.042,Vector3(.334,.069,.121),NAVY)
					_box(Y*s*(.273+j*.076)+Z*.031,Vector3(.112,.056,.024),STEEL)
			_stem(-Z*.129,Z*.083,.32,.32,STEEL,20)
			_stem(Z*.083,Z*.12,.311,.31,CORAL,20)
			_stem(Z*.12,Z*.132,.247,.247,INK,20)
			for j in 12:
				var d:=Y.rotated(Z,TAU*j/12)
				_rod(d*.183+Z*.14,d*.22+Z*.14,.013,MINT)
			_rod(Z*.159,Vector3(-.109,.086,.159),.025,WHITE)
			_rod(Z*.16,Vector3(.148,.103,.16),.016,WHITE)
			_rod(Z*.181,-Y*.154+Z*.181,.01,GOLD)
			_stem(X*.305,X*.371,.071,.071,STEEL)
		9: # Rescue line and winding handle.
			_stem(-Z*.188,Z*.117,.26,.26,NAVY,16)
			for j in 7:
				_stem(Z*(-.195+j*.046),Z*(-.154+j*.046),.31,.31,GOLD if j%2 else CORAL,18)
			for s in [-1,1]:
				var p: Vector3=Z*(s*.19-.041)
				_hoop(p,.353,.044,CYAN)
				for k in 5: _rod(p,p+Y.rotated(Z,TAU*k/5)*.333,.04,CYAN)
			_stem(Z*.121,Z*.237,.111,.111,NAVY,12)
			_rod(Z*.238,Vector3(.169,.134,.238),.037,WHITE)
			_stem(Vector3(.169,.134,.209),Vector3(.169,.134,.333),.06,.06,CORAL)
			_rod(-X*.28,Vector3(-.428,-.255,0),.028,GOLD)
			_hoop(Vector3(-.428,-.331,0),.073,.026,STEEL)
		10: # Striped marker float with a diver-down flag.
			_stem(-Y*.411,Y*.249,.064,.064,NAVY)
			_oval(-Y*.113,Vector3(.358,.227,.358),CORAL,16)
			_stem(-Y*.153,-Y*.064,.365,.365,WHITE,16)
			_rod(Vector3(-.131,.078,0),Vector3(-.131,.498,0),.026,STEEL)
			_box(Vector3(.099,.342,0),Vector3(.426,.244,.042),Color("#ff3339"))
			for s in [-1,1]:
				_rod(Vector3(-.091,.436,.022*s),Vector3(.287,.246,.022*s),.032,WHITE)
		11: # Field notes, pencil and clip.
			_box(Vector3.ZERO,Vector3(.617,.798,.105),CYAN)
			_box(Z*.064,Vector3(.536,.713,.048),WHITE)
			_box(Vector3(0,.352,.09),Vector3(.33,.138,.079),NAVY)
			_hoop(Vector3(0,.42,.086),.066,.022,STEEL)
			for j in 4:
				var p:=Vector3(-.198,.147-.113*j,.101)
				_box(p,Vector3(.071,.064,.02),CORAL if j<2 else STEEL)
				_box(p+X*.246,Vector3(.296,.027,.021),NAVY)
			_rod(Vector3(.264,-.174,.137),Vector3(.416,.361,.137),.04,GOLD)
			_stem(Vector3(.264,-.174,.137),Vector3(.234,-.269,.137),.044,.004,INK)
		12: # Binoculars with twin sunshades and coated glass.
			_box(Vector3.ZERO,Vector3(.553,.225,.224),GOLD)
			_stem(-Z*.073,Z*.144,.102,.102,NAVY,12)
			for s in [-1,1]:
				var p: Vector3=X*.243*s
				_stem(p-Z*.357,p+Z*.204,.133,.218,NAVY,14)
				_stem(p-Z*.372,p-Z*.281,.167,.167,CYAN,14)
				_stem(p+Z*.198,p+Z*.292,.228,.228,GOLD,16)
				_stem(p+Z*.286,p+Z*.31,.178,.178,INK,16)
				_oval(p+Z*.312,Vector3(.141,.141,.025),CYAN,12)
				_oval(p+Vector3(-.037,.044,.337),Vector3(.054,.045,.01),WHITE,7)
		13: # Brass diving helmet and barred porthole.
			_oval(Y*.044,Vector3(.378,.372,.341),GOLD,18)
			_stem(-Y*.393,-Y*.237,.43,.266,Color("#ca6834"),16)
			_stem(-Y*.397,-Y*.352,.431,.431,GOLD,16)
			_stem(Z*.226,Z*.318,.273,.273,Color("#b96527"),20)
			_stem(Z*.32,Z*.348,.225,.225,NAVY,20)
			_hoop(Z*.35,.237,.03,GOLD)
			for s in [-1,1]:
				_stem(X*.314*s,X*.424*s,.178,.161,GOLD,16)
				_stem(X*.425*s,X*.459*s,.128,.128,NAVY,16)
				_rod(Vector3(s*.08,-.204,.355),Vector3(s*.08,.204,.355),.014,GOLD)
				_rod(Vector3(-.209,s*.08,.36),Vector3(.209,s*.08,.36),.014,GOLD)
				_oval(Vector3(s*.254,-.321,.25),Vector3.ONE*.033,MINT,7)
			_hoop(Y*.417,.073,.023,GOLD)
		14: # Pearl lantern in an open cage with curved handles.
			_hoop(Y*.352,.116,.025,GOLD)
			_oval(Vector3.ZERO,Vector3.ONE*.23,Color("#e5c8ff"),16)
			_oval(Z*.022+Y*.024,Vector3.ONE*.216,ICE_BLUE,14)
			_oval(Vector3(-.076,.087,.194),Vector3.ONE*.055,Color.WHITE)
			for s in [-1,1]:
				_stem(Y*.21*s,Y*.265*s,.292,.292,GOLD,16)
				_stem(Y*.266*s,Y*.364*s,.261,.104,ROCK,12)
				_oval(Y*.332*s+Z*.16,Vector3(.053,.06,.04),MINT,8)
			for j in 4:
				var d:=X.rotated(Y,PI*.25+j*PI*.5)
				for s in [-1,1]: _rod(d*.356,d*.238+Y*.248*s,.022,GOLD)
				_oval(d*.354,Vector3.ONE*.047,ORCHID)
			_oval(-Y*.392,Vector3.ONE*.063,GOLD,8)
		15: # Sextant with a graduated arc, telescope and index arm.
			var pivot:=Y*.289
			for j in 20:
				var a:=-.73+.073*j
				var d:=-Y.rotated(Z,a)
				_rod(pivot+d*.674,pivot-Y.rotated(Z,a+.073)*.674,.045,GOLD)
				_rod(pivot+d*.619+Z*.042,pivot+d*(.716 if j%5==0 else .67)+Z*.042,.011,WHITE)
				if j%5==0: _rod(pivot,pivot+d*.653,.024,Color("#cf7036"))
			_rod(pivot,pivot-Y.rotated(Z,.73)*.674,.03,GOLD)
			_rod(-X*.389+Y*.117,X*.277+Y*.117,.063,NAVY)
			for s in [-1,1]:
				var p: Vector3=Y*.117+X*(.312*s-.058)
				_stem(p-X*.041,p+X*.041,.092,.092,GOLD,12)
			_rod(pivot+Z*.094,Vector3(.184,-.381,.094),.031,MINT)
			_stem(pivot+Z*.072,pivot+Z*.141,.124,.124,GOLD,12)
			_oval(pivot+Z*.139,Vector3.ONE*.071,CYAN)
			for j in 8:
				var d:=X.rotated(Z,j*PI*.25)
				_stem(pivot+d*.106+Z*.11,pivot+d*.188+Z*.11,.036,.003,GOLD,5)
	return _mesh()

# Four shelves in the Dive Shop, with a separate brass trim for the rare gear.
func cabinet() -> ArrayMesh:
	_box(Vector3(0,1.205,-.285),Vector3(3.38,2.41,.10),NAVY)
	for s in [-1,1]:
		_box(Vector3(s*1.655,1.20,0),Vector3(.11,2.4,.66),FUR)
		_box(Vector3(s*1.65,1.20,.34),Vector3(.036,2.4,.026),GOLD)
	for j in 5:
		var h:=.08+j*.56
		_box(Y*h,Vector3(3.41,.096,.63),FUR)
		_box(Y*(h+.052),Vector3(3.44,.023,.68),GOLD)
		if j==4: break
		for i in 4:
			var x:=(i-1.5)*.8
			var rare:=j==0 and i>0
			_box(Vector3(x,h+.27,-.222),Vector3(.78,.46,.036),ROCK if rare else Color("#175979"))
			_box(Vector3(x,h,.322),Vector3(.737,.096,.03),Color("#723c29") if rare else INK)
			for s in [-1,1]: _oval(Vector3(x+.346*s,h,.343),Vector3.ONE*.012,GOLD,6)
	_box(Vector3(0,2.461,0),Vector3(3.47,.13,.7),FUR)
	_box(Vector3(0,2.46,.356),Vector3(1.93,.134,.044),NAVY)
	return _mesh()

func wake() -> ArrayMesh:
	for i in 16:
		var a:=i*2.397
		var p:=Vector3(.42*cos(a),.07*i,.42*sin(a)-.14*i)
		_oval(p,Vector3.ONE*(.026+.025*(i%3)),MINT if i%2 else WHITE,6)
	return _mesh()

func capsule() -> ArrayMesh:
	_hoop(Vector3.ZERO,.719,.023,MINT)
	_hoop(Vector3.ZERO,.655,.011,WHITE)
	for j in 8:
		var p:=Y.rotated(Z,TAU*j/8)*.72
		_oval(p,Vector3.ONE*(.062 if j%2==0 else .027),GOLD,6)
	return _mesh()
