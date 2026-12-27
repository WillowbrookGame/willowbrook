extends "res://game/scuba/kestrel_art.gd"
## Each block is baked separately, so a visit to the canyon needn't build the sound.
const REEFS:=[[126,-28,5,6],[139,-32,9,4],[168,-29,11,6],[177,-33,12,4],[204,-27,9,7],[227,-42,16,7],[229,-74,21,8],[219,-99,14,9],[180,-102,18,8],[144,-101,11,8],[122,-85,10,4],[151,-69,15,8],[183,-66,11,6],[164,-77,8,4]]
# The moorings sit outside the turning circle. Keep the gate on the straight
# leg so the stern clears it before the ship banks toward the outer reef.
const MOORINGS:=[Vector3(150,-9,-57),Vector3(165,-9,-57)]
const GATE:=Vector3(183,-10.94,-46)
const MOSS:=Color("#22baa7")
const ROCK:=Color("#334979")
const VIOLET:=Color("#aa73ff")
const PINK:=Color("#ff7199")

static func bed(z: float) -> float:
	return -17.4-clampf(-30-z,0,30)*.42

func basin() -> ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=611
	for x in range(115,275,4):
		for z in range(-147,24,3):
			var a:=Vector3(x,bed(z)-.065,z)
			var b:=Vector3(x,bed(z+3)-.065,z+3)
			_quad(a,b,b+4*X,a+4*X,Color("#347693").lightened(rng.randf()*.09))
	for spec in REEFS:
		var at:=Vector3(spec[0],bed(spec[1])-.3,spec[1])
		var height:=float(spec[2])
		var r:=float(spec[3])
		for i in 4:
			var p:=at+UP*i*height*.25
			_stem(p,p+UP*(height*.25+.13),r*(1-i*.16),r*(.78-i*.16),ROCK.lightened(i*.045),8)
			_disc(p+UP*height*.25,UP,r*(.82-i*.16),MOSS if i==3 else SLATE,.31)
	# Two mooring towers at the berth and the giant survey gate ahead of the bow.
	for top: Vector3 in MOORINGS:
		var p:=Vector3(top.x,bed(top.z),top.z)
		_stem(p,top,1.64,.58,NAVY)
		for j in 6:
			_disc(top-UP*(1+j*2),UP,1+j*.086,AMBER,.34)
		_disc(top+UP*.47,UP,.77,AQUA,1.05)
		_disc(top+UP*1.06,UP,1.02,CREAM,.2)
	for z: float in [GATE.z-10,GATE.z+10]:
		var p:=Vector3(GATE.x,bed(z),z)
		_stem(p,Vector3(GATE.x,-8,z),2.78,1.29,ROCK,9)
		for j in 6:
			_disc(Vector3(GATE.x,-9-j*2,z),UP,1.55+.12*j,AQUA if j%2 else AMBER,.38)
	for offset: int in [-1,1]:
		var p:=GATE+X*offset
		_rim(p,UP,Z,10,.52,SLATE,32)
		_rim(p,UP,Z,9.45,.18,AQUA,32)
		for i in 18:
			var d:=UP.rotated(X,i*TAU/18)
			_disc(p+d*9.95,X,.31,AMBER,.79)
	return _mesh()

func garden() -> ArrayMesh:
	var rng:=RandomNumberGenerator.new()
	rng.seed=41091
	for j in 102:
		var x:=rng.randf_range(121,233)
		var z:=rng.randf_range(-105,-24)
		var base:=Vector3(x,bed(z),z)
		var color: Color=[VIOLET,MOSS,PINK,AMBER][j%4]
		for i in 4:
			var r:=rng.randf_range(.13,.71)
			var d:=X.rotated(UP,i*2.39)*rng.randf_range(.4,2.2)
			var top:=base+d+UP*rng.randf_range(.83,3.9)
			_stem(base,top,r*.42,r,color,6)
			_stem(top,top+UP*.25,r,r*.42,ICE,6)
	# Luminous twisted sea fans flanking both sides of the passage.
	for spec in REEFS:
		var p:=Vector3(spec[0],bed(spec[1])+spec[2],spec[1])
		for j in 5:
			var d:=X.rotated(UP,j*2.39)
			var h:=minf(-p.y-1,rng.randf_range(3,10))
			var prev:=p
			for i in range(1,7):
				var tip:=p+UP*h*i/6+d.rotated(UP,i*.31)*i*.42
				_stem(prev,tip,.36-i*.038,.32-i*.036,VIOLET if j%2 else MOSS,5)
				var bulb:=tip+d*.74+UP*.29
				_stem(tip,bulb,.15,.065,AMBER,5)
				_stem(bulb-UP*.22,bulb+UP*.21,.215,.13,AQUA if j%2 else PINK,6)
				prev=tip
	return _mesh()
